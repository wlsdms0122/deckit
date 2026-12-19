//
//  SurfaceSource.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import SwiftUI
import Deck

// What draws the surface of a window: its content hosted in a borderless window of its own, far off any screen,
// ordered in but never activated, at the size the app lays the surface. Its layer is handed to `carrier` once,
// `context` the id it is shown by where the carrier has one. Each tick, once something changed, its layer tree is
// rendered to the carrier; while the carrier did not take it, it stays changed and the next tick tries again. What
// its SwiftUI content marks is read by `reading`, settled each tick, each count it seals told to `sealed`. With
// `overlay`, what its content presents is placed there rather than drawn in it.
@MainActor
final class SurfaceSource {
    // MARK: - Property
    private static let origin = CGPoint(x: -20000, y: -20000)
    private static let size = CGSize(width: 1, height: 1)
    private static let modifiers: [String: NSEvent.ModifierFlags] = [
        "alt": .option, "control": .control, "meta": .command, "shift": .shift
    ]
    private static let escape: UInt16 = 53
    // The event of each kind of the pointer's, by the button: the primary, any other, the secondary.
    private static let pointers: [String: [NSEvent.EventType]] = [
        "down": [.leftMouseDown, .otherMouseDown, .rightMouseDown],
        "up": [.leftMouseUp, .otherMouseUp, .rightMouseUp],
        "drag": [.leftMouseDragged, .otherMouseDragged, .rightMouseDragged],
        "move": [.mouseMoved, .mouseMoved, .mouseMoved]
    ]

    let reading: SurfaceReading?
    private(set) var context: UInt32?
    private let id: Int
    private let carrier: any SurfaceCarrier
    private let window: SurfaceWindow
    private let view: NSView
    private let presentations: OpenPresentations
    private let wheel = SurfaceWheel()
    private let modifiers = SurfaceModifiers()
    private let dragRegions = SurfaceDragRegions()
    private let filesDrops = SurfaceFilesDrops()
    private var ticker: SurfaceTicker?
    private var changed = true

    // MARK: - Initializer
    init(
        id: Int,
        content: WindowContent,
        carrier: any SurfaceCarrier,
        overlay: PresentationOverlay? = nil,
        sealed: @escaping (String, Int) -> Void
    ) {
        self.id = id
        self.carrier = carrier
        window = SurfaceWindow(
            contentRect: CGRect(origin: Self.origin, size: Self.size),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let presentations = OpenPresentations()
        self.presentations = presentations
        switch content {
        case let .view(root):
            let reading = SurfaceReading(
                size: { [weak window] in window?.contentView?.bounds.size ?? .zero },
                sealed: sealed
            )
            self.reading = reading
            let read = root
                .modifier(PresentationLayer(open: presentations, overlay: overlay))
                .coordinateSpace(.named(SurfaceReading.space))
                .environment(\.surfaceWheel, wheel)
                .environment(\.surfaceModifiers, modifiers)
                .environment(\.surfaceWindow, id)
                .onPreferenceChange(ReadParts.self) { [weak reading] parts in
                    MainActor.assumeIsolated { reading?.update(parts) }
                }
                .onPreferenceChange(DragRegions.self) { [dragRegions] rects in
                    MainActor.assumeIsolated { dragRegions.rects = rects }
                }
                .onPreferenceChange(FilesDropTargets.self) { [filesDrops] targets in
                    MainActor.assumeIsolated { filesDrops.targets = targets }
                }
            let hosting = SurfaceHostingView(rootView: AnyView(read))
            reading.view = hosting
            view = hosting
            hosting.onChange = { [weak self] in self?.changed = true }

        case let .appKit(appKit):
            reading = nil
            view = appKit
        }
        view.wantsLayer = true
        window.contentView = view
        window.onChange = { [weak self] in self?.changed = true }
        window.orderFrontRegardless()
        context = view.layer.flatMap { carrier.show(id, $0) }
        let ticker = SurfaceTicker { [weak self] in self?.tick() }
        self.ticker = ticker
        ticker.start()
    }

    // MARK: - Public
    // The app laid the surface at `width` by `height` points times `scale`.
    func sized(width: Double, height: Double, scale: Double) throws {
        try carrier.size(id, width: width, height: height, scale: scale)
        window.setFrame(CGRect(origin: Self.origin, size: CGSize(width: width, height: height)), display: false)
        changed = true
    }

    // An event of the pointer or keyboard the app put, in the surface's points from its top left: a press, a move or
    // a let go is posted into the app's queue, so a control's tracking loop hears what follows; a key goes to the
    // window at once, but Escape closes the last presentation open, if any; a turn of the wheel, `deltaX` and `deltaY`
    // down and to the right, goes to the part that takes it there, else scrolls the scroll view there it moves; a
    // change of the modifier keys, `modifiers` those held after it, goes to the parts that hear them; a drag of files
    // the shell carries, over a point or gone, and its `files` dropped at a point, go to the files drop target there.
    // Whether a key down or a drop was taken.
    func input(_ event: [JSONName: JSONValue]) -> Bool {
        changed = true
        var flags = NSEvent.ModifierFlags()
        if case let .array(names)? = event["modifiers"] {
            for name in names { flags.formUnion(Self.text(name).flatMap { Self.modifiers[$0] } ?? []) }
        }
        let type = Self.text(event["type"]) ?? ""
        switch type {
        case "keyDown", "keyUp":
            let characters = Self.text(event["characters"]) ?? ""
            guard let made = window.keyEvent(
                type == "keyDown" ? .keyDown : .keyUp,
                characters: characters,
                modifiers: flags,
                code: UInt16(Self.number(event["code"]) ?? 0),
                isARepeat: event["repeat"] == .bool(true)
            ) else { return false }
            if type == "keyDown", made.keyCode == Self.escape || characters == "\u{1B}", presentations.closeLast() {
                return true
            }
            window.missed = false
            window.sendEvent(made)
            return type == "keyDown" && !window.missed

        case "flagsChanged":
            modifiers.change(to: flags)
            return false

        case "scroll":
            let point = CGPoint(x: Self.number(event["x"]) ?? 0, y: Self.number(event["y"]) ?? 0)
            let delta = CGVector(dx: Self.number(event["deltaX"]) ?? 0, dy: Self.number(event["deltaY"]) ?? 0)
            if !wheel.turn(at: point, by: delta), let scroll = scrollView(at: point, by: delta) {
                Self.scroll(scroll, by: delta)
            }
            return false

        case "dragOver":
            filesDrops.drag(at: CGPoint(x: Self.number(event["x"]) ?? 0, y: Self.number(event["y"]) ?? 0))
            return false

        case "dragExit":
            filesDrops.drag(at: nil)
            return false

        case "drop":
            guard case let .array(values)? = event["files"] else { return false }
            return filesDrops.drop(
                values.compactMap(Self.text),
                at: CGPoint(x: Self.number(event["x"]) ?? 0, y: Self.number(event["y"]) ?? 0)
            )

        case "text":
            guard let client = window.firstResponder as? NSTextInputClient else { return false }
            let none = NSRange(location: NSNotFound, length: 0)
            client.insertText(Self.text(event["text"]) ?? "", replacementRange: none)
            return true

        default:
            let button = Int(Self.number(event["button"]) ?? 0)
            guard let kind = Self.pointer(type, button: button), let made = NSEvent.mouseEvent(
                with: kind,
                location: CGPoint(
                    x: Self.number(event["x"]) ?? 0,
                    y: view.bounds.height - (Self.number(event["y"]) ?? 0)
                ),
                modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: Int(Self.number(event["count"]) ?? 1),
                pressure: type == "down" ? 1 : 0
            ) else { return false }
            NSApp.postEvent(made, atStart: false)
            return false
        }
    }

    // Whether `event`, an event the app put, is a press on a drag region of the content, which drags the window.
    func drags(_ event: [JSONName: JSONValue]) -> Bool {
        guard Self.text(event["type"]) == "down" else { return false }
        return dragRegions.drags(
            at: CGPoint(x: Self.number(event["x"]) ?? 0, y: Self.number(event["y"]) ?? 0),
            button: Int(Self.number(event["button"]) ?? 0)
        )
    }

    // A press fell outside its content, on a page laid in it: what it presents is put away.
    func pressedOutside() {
        _ = presentations.closeAll()
    }

    func end() {
        ticker?.stop()
        ticker = nil
        carrier.forget(id)
        window.orderOut(nil)
        window.close()
        (view as? SurfaceHostingView)?.rootView = AnyView(EmptyView())
        window.contentView = nil
    }

    // Renders the layer once something changed: its ticker calls it each tick.
    func tick() {
        reading?.frame()
        guard changed, let layer = view.layer else { return }
        view.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        do {
            if try carrier.render(id, layer) { changed = false }
        } catch {
            log("surface \(id) not rendered: \(error)")
        }
    }

    // The event of the pointer's of the kind `type`, `button` numbered as a seat and the web number it: 0 the
    // primary, 1 the middle, 2 the secondary, any other an other; nil for a kind of none.
    static func pointer(_ type: String, button: Int) -> NSEvent.EventType? {
        guard let kind = pointers[type] else { return nil }
        return kind[button == 0 || button == 2 ? button : 1]
    }

    // MARK: - Private
    // The scroll view laid last of those shown over `point`, from the surface's top left, that `delta` moves: one
    // that cannot move that way, as a scroller sideways alone for a turn down or one at its end, passes the turn on
    // to the one holding it, as the web's wheel does.
    private func scrollView(at point: CGPoint, by delta: CGVector) -> NSScrollView? {
        let inView = view.isFlipped ? point : CGPoint(x: point.x, y: view.bounds.height - point.y)
        var found: NSScrollView?
        var next = [view]
        while let one = next.popLast() {
            if let scroll = one as? NSScrollView, !scroll.isHiddenOrHasHiddenAncestor,
                scroll.convert(scroll.visibleRect, to: view).contains(inView),
                Self.origin(of: scroll, by: delta) != scroll.contentView.bounds.origin {
                found = scroll
            }
            next += one.subviews.reversed()
        }
        return found
    }

    // `scroll` scrolled by `delta` points, down and to the right, held between its content's ends.
    private static func scroll(_ scroll: NSScrollView, by delta: CGVector) {
        guard let to = origin(of: scroll, by: delta) else { return }
        scroll.contentView.scroll(to: to)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    // Where `scroll`'s clip view starts once scrolled by `delta`, held between its content's ends; nil where it has
    // no content.
    private static func origin(of scroll: NSScrollView, by delta: CGVector) -> CGPoint? {
        guard let document = scroll.documentView else { return nil }
        let clip = scroll.contentView
        let most = CGPoint(
            x: max(0, document.frame.width - clip.bounds.width),
            y: max(0, document.frame.height - clip.bounds.height)
        )
        let down = document.isFlipped ? delta.dy : -delta.dy
        return CGPoint(
            x: min(max(0, clip.bounds.minX + delta.dx), most.x),
            y: min(max(0, clip.bounds.minY + down), most.y)
        )
    }

    private static func number(_ value: JSONValue?) -> Double? {
        guard case let .number(number)? = value else { return nil }
        return number
    }

    private static func text(_ value: JSONValue?) -> String? {
        guard case let .string(text)? = value else { return nil }
        return text
    }
}
