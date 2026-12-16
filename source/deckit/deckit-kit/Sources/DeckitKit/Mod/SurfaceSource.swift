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
// ordered in but never activated, at the size the app lays the surface. Each tick, once something changed, its layer
// tree is rendered into the surface's back buffer; while the app still uses that buffer, it stays changed and the next
// tick tries again. What its SwiftUI content marks is read by `reading`, settled each tick, each count it seals told
// to `sealed`; while a part it marks as animating runs, `animation` makes each tick render.
@MainActor
final class SurfaceSource {
    // MARK: - Property
    private static let origin = CGPoint(x: -20000, y: -20000)
    private static let size = CGSize(width: 1, height: 1)
    private static let modifiers: [String: NSEvent.ModifierFlags] = [
        "alt": .option, "control": .control, "meta": .command, "shift": .shift
    ]
    private static let escape: UInt16 = 53
    // The event of each kind of the pointer's, by the button: the left, the right, any other.
    private static let pointers: [String: [NSEvent.EventType]] = [
        "down": [.leftMouseDown, .rightMouseDown, .otherMouseDown],
        "up": [.leftMouseUp, .rightMouseUp, .otherMouseUp],
        "drag": [.leftMouseDragged, .rightMouseDragged, .otherMouseDragged],
        "move": [.mouseMoved, .mouseMoved, .mouseMoved]
    ]

    let reading: SurfaceReading?
    private let animation: SurfaceAnimation
    private let id: Int
    private let frames: any SurfaceTarget
    private let window: SurfaceWindow
    private let view: NSView
    private let presentations: OpenPresentations
    private var ticker: SurfaceTicker?
    private var changed = true

    // MARK: - Initializer
    init(id: Int, content: WindowContent, frames: any SurfaceTarget, sealed: @escaping (String, Int) -> Void) {
        self.id = id
        self.frames = frames
        window = SurfaceWindow(
            contentRect: CGRect(origin: Self.origin, size: Self.size),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let presentations = OpenPresentations()
        self.presentations = presentations
        let animation = SurfaceAnimation()
        self.animation = animation
        switch content {
        case let .view(root):
            let reading = SurfaceReading(
                size: { [window] in window.contentView?.bounds.size ?? .zero },
                sealed: sealed
            )
            self.reading = reading
            let read = root
                .modifier(PresentationLayer(open: presentations))
                .coordinateSpace(.named(SurfaceReading.space))
                .onPreferenceChange(ReadParts.self) { parts in
                    MainActor.assumeIsolated { reading.update(parts) }
                }
                .onPreferenceChange(Animating.self) { running in
                    MainActor.assumeIsolated { animation.update(running) }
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
        let ticker = SurfaceTicker { [weak self] in self?.tick() }
        self.ticker = ticker
        ticker.start()
    }

    // MARK: - Public
    // The app laid the surface at `width` by `height` points times `scale`.
    func sized(width: Double, height: Double, scale: Double) throws {
        try frames.size(id, width: width, height: height, scale: scale)
        window.setFrame(CGRect(origin: Self.origin, size: CGSize(width: width, height: height)), display: false)
        changed = true
    }

    // An event of the pointer or keyboard the app put, in the surface's points from its top left: a press, a move or
    // a let go is posted into the app's queue, so a control's tracking loop hears what follows; a key goes to the
    // window at once, but Escape closes the last presentation open, if any. Whether a key down was taken.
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
            guard let made = NSEvent.keyEvent(
                with: type == "keyDown" ? .keyDown : .keyUp,
                location: .zero,
                modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: event["repeat"] == .bool(true),
                keyCode: UInt16(Self.number(event["code"]) ?? 0)
            ) else { return false }
            if type == "keyDown", made.keyCode == Self.escape || characters == "\u{1B}", presentations.closeLast() {
                return true
            }
            window.missed = false
            window.sendEvent(made)
            return type == "keyDown" && !window.missed

        case "text":
            guard let client = window.firstResponder as? NSTextInputClient else { return false }
            let none = NSRange(location: NSNotFound, length: 0)
            client.insertText(Self.text(event["text"]) ?? "", replacementRange: none)
            return true

        default:
            let button = Int(Self.number(event["button"]) ?? 0)
            guard let kind = Self.pointers[type], let made = NSEvent.mouseEvent(
                with: kind[min(button, 2)],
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

    func end() {
        ticker?.stop()
        ticker = nil
        frames.forget(id)
        window.orderOut(nil)
        window.close()
    }

    // Renders the layer once something changed: its ticker calls it each tick.
    func tick() {
        reading?.frame()
        if animation.due() { changed = true }
        guard changed, let layer = view.layer else { return }
        view.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        do {
            if try frames.render(id, layer) { changed = false }
        } catch {
            log("surface \(id) not rendered: \(error)")
        }
    }

    // MARK: - Private
    private static func number(_ value: JSONValue?) -> Double? {
        guard case let .number(number)? = value else { return nil }
        return number
    }

    private static func text(_ value: JSONValue?) -> String? {
        guard case let .string(text)? = value else { return nil }
        return text
    }
}
