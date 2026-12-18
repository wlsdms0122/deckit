//
//  WindowHandle.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import Deck
import DeckitWire

// A window the mod opened, by the id the app gave it: closed by the mod, by a person, or at the lifecycle's end.
// `onClosed` hears it once it closes, whoever closed it. With a carrier, a source draws its content, and the app is
// told the context it is shown by where it has one. `title`
// is the one the mod last gave it. `onEvent` hears each change of its state the app tells, `didClose` as it closes;
// `isKey` and `room`, the room a panel window in the bar has, are as the app last told them. What its content
// presents is drawn in its overlay, opened the first time something is presented, a surface of its own the app
// answered; `onOverlay` hears that surface's id.
@MainActor
public final class WindowHandle {
    // MARK: - Property
    public let id: Int
    public private(set) var isClosed = false
    public private(set) var title: String
    public private(set) var isKey = false
    public private(set) var room: CGSize?
    public var onClosed: (() -> Void)?
    public var onEvent: ((WindowEvent) -> Void)?
    private var isShown = false
    private var size: CGSize?
    var onOverlay: ((Int) -> Void)?
    private unowned let handle: DeckitHandle
    private let carrier: (any SurfaceCarrier)?
    private var source: SurfaceSource?
    private let overlay: PresentationOverlay
    private let overlayContent: WindowContent
    private var isOverlayAsked = false
    private var overlaySurface: Int?
    private var overlaySource: SurfaceSource?
    private var drawn: [CGRect] = []

    // MARK: - Initializer
    init(
        id: Int,
        title: String,
        content: WindowContent,
        overlay: PresentationOverlay,
        overlayContent: WindowContent,
        handle: DeckitHandle,
        carrier: (any SurfaceCarrier)?
    ) {
        self.id = id
        self.title = title
        self.handle = handle
        self.carrier = carrier
        self.overlay = overlay
        self.overlayContent = overlayContent
        source = carrier.map { carrier in
            Self.source(id: id, content: content, carrier: carrier, overlay: overlay, handle: handle)
        }
        overlay.onPlaced = { [weak self] placed in self?.placed(placed) }
        overlay.onDrawn = { [weak self] regions in self?.drew(regions) }
    }

    // MARK: - Lifecycle
    // The app told it closed: it resigns key and disappears first where it was key or shown.
    func closed() {
        guard !isClosed else { return }
        isClosed = true
        source?.end()
        source = nil
        overlaySource?.end()
        overlaySource = nil
        let was = (shown: isShown, key: isKey)
        isShown = false
        isKey = false
        if was.key { onEvent?(.didResignKey) }
        if was.shown { onEvent?(.didDisappear) }
        onClosed?()
        onEvent?(.didClose)
    }

    // The app told its state: whether it is shown, whether it is key, its size, and the room it has in the bar or null.
    // It appears before it becomes key, and resigns key before it disappears.
    func told(_ state: [JSONName: JSONValue]) {
        guard !isClosed else { return }
        let shown = state["shown"] == .bool(true)
        let key = state["key"] == .bool(true)
        var room: CGSize?
        if case let .object(size)? = state["room"], case let .number(width)? = size["width"],
            case let .number(height)? = size["height"] {
            room = CGSize(width: width, height: height)
        }
        var size: CGSize?
        if case let .number(width)? = state["width"], case let .number(height)? = state["height"] {
            size = CGSize(width: width, height: height)
        }
        let was = (shown: isShown, key: isKey, size: self.size, room: self.room)
        isShown = shown
        isKey = key
        self.size = size
        self.room = room
        if shown && !was.shown { onEvent?(.didAppear) }
        if was.key && !key { onEvent?(.didResignKey) }
        if !was.key && key { onEvent?(.didBecomeKey) }
        if was.shown && !shown { onEvent?(.didDisappear) }
        if let wasSize = was.size, wasSize != size { onEvent?(.didResize) }
        if was.room != room { onEvent?(.didChangeRoom) }
    }

    // The app laid its surface `surface`, its content's or its overlay's, at `width` by `height` points times `scale`.
    func sized(_ surface: Int, width: Double, height: Double, scale: Double) throws {
        guard let source = source(of: surface), !isClosed else {
            return log("surface \(surface) sized with no carrier")
        }
        try source.sized(width: width, height: height, scale: scale)
    }

    // An event of the pointer or keyboard the app put into its surface `surface`: whether a key down was taken.
    func input(_ surface: Int, _ event: [JSONName: JSONValue]) -> Bool {
        guard let source = source(of: surface), !isClosed else { return false }
        return source.input(event)
    }

    // Whether `event`, put into its surface `surface`, is a press on a drag region of the content.
    func drags(_ surface: Int, _ event: [JSONName: JSONValue]) -> Bool {
        guard let source = source(of: surface), !isClosed else { return false }
        return source.drags(event)
    }

    // What the reader of its surface `surface` answers `call`, one of a page reader's calls; nil where nothing reads
    // it.
    func read(_ surface: Int, _ call: String) -> JSONValue? {
        guard let source = source(of: surface), !isClosed else { return nil }
        return source.reading?.answer(call)
    }

    // A page laid in its content was pressed: what the content presents is put away.
    func pagePressed() {
        source?.pressedOutside()
    }

    // The app told where its overlay is laid, from its content's top left.
    func framed(_ frame: [JSONName: JSONValue]) {
        guard case let .number(x)? = frame["x"], case let .number(y)? = frame["y"] else { return }
        overlay.lay(at: CGPoint(x: x, y: y))
    }

    // MARK: - Public
    // Its title, as its bar shows it.
    public func setTitle(_ title: String) throws {
        guard !isClosed else { return }
        try handle.tell(Channels.ShellWindow.setTitle, ["id": .number(Double(id)), "title": .string(title)])
        self.title = title
    }

    public func close() throws {
        guard !isClosed else { return }
        try handle.tell(Channels.ShellWindow.close, ["id": .number(Double(id))])
    }

    // A view under an anchor or at a place put away for the person it is shown for, or shown where it is not;
    // nothing for any other window.
    public func toggle() throws {
        guard !isClosed else { return }
        try handle.tell(Channels.ShellWindow.toggle, ["id": .number(Double(id))])
    }

    // Its size, `width` by `height` points, each above 0.
    public func resize(width: Double, height: Double) throws {
        guard width > 0, height > 0 else {
            throw DeckitError.call("INVALID_ARGUMENT", "resize takes a width and a height above 0")
        }
        guard !isClosed else { return }
        let body: [JSONName: JSONValue] = [
            "id": .number(Double(id)),
            "width": .number(width),
            "height": .number(height)
        ]
        try handle.tell(Channels.ShellWindow.resize, body)
    }

    // A drag that moves it, `dx`, `dy` from the press on the screen, told as it begins where it pressed in the
    // content (`pressed`).
    public func move(_ phase: WindowMovePhase, dx: Double, dy: Double, pressed: CGPoint? = nil) throws {
        guard !isClosed else { return }
        var body: [JSONName: JSONValue] = [
            "id": .number(Double(id)),
            "phase": .string(phase.rawValue),
            "dx": .number(dx),
            "dy": .number(dy)
        ]
        if let pressed {
            body["x"] = .number(pressed.x)
            body["y"] = .number(pressed.y)
        }
        try handle.tell(Channels.ShellWindow.move, body)
    }

    // The anchors it names in its content, each id once, each rect no wider and no higher than 0 at the least, and
    // each id and mod a text of 1 to 128 characters.
    public func setAnchors(_ anchors: [WindowAnchorRect]) throws {
        let named = { (text: String) in !text.isEmpty && text.count <= 128 }
        let held = anchors.allSatisfy { anchor in
            named(anchor.id) && named(anchor.mod) && anchor.rect.size.width >= 0 && anchor.rect.size.height >= 0
        }
        guard held, Set(anchors.map(\.id)).count == anchors.count else {
            throw DeckitError.call(
                "INVALID_ARGUMENT",
                "setAnchors takes [{ id, rect: { x, y, width, height }, mod }], each id once"
            )
        }
        guard !isClosed else { return }
        let told: [JSONValue] = anchors.map { anchor in
            let rect: JSONValue = .object([
                "x": .number(anchor.rect.origin.x),
                "y": .number(anchor.rect.origin.y),
                "width": .number(anchor.rect.size.width),
                "height": .number(anchor.rect.size.height)
            ])
            return .object(["id": .string(anchor.id), "rect": rect, "mod": .string(anchor.mod)])
        }
        try handle.tell(Channels.ShellWindow.setAnchors, ["id": .number(Double(id)), "anchors": .array(told)])
    }

    // MARK: - Private
    // A source drawing `content` on surface `id`, the app told the context it is shown by where it has one.
    private static func source(
        id: Int,
        content: WindowContent,
        carrier: any SurfaceCarrier,
        overlay: PresentationOverlay?,
        handle: DeckitHandle
    ) -> SurfaceSource {
        let source = SurfaceSource(id: id, content: content, carrier: carrier, overlay: overlay) {
            [weak handle] key, count in
            let reading: JSONValue = .object(["key": .string(key), "count": .number(Double(count))])
            try? handle?.tell(Channels.ShellSurface.reading, ["id": .number(Double(id)), "reading": reading])
        }
        if let context = source.context {
            let shown: [JSONName: JSONValue] = [
                "id": .number(Double(id)),
                "carrier": .string(SurfaceLayers.carrier),
                "context": .number(Double(context))
            ]
            try? handle.tell(Channels.ShellSurface.show, shown)
        }

        return source
    }

    private func source(of surface: Int) -> SurfaceSource? {
        if surface == id { return source }
        return surface == overlaySurface ? overlaySource : nil
    }

    // Its content placed what it presents: the overlay is opened the first time anything is.
    private func placed(_ placed: [PlacedPresentation]) {
        guard !isClosed else { return }
        if placed.isEmpty { return drew([]) }
        guard !isOverlayAsked else { return }
        isOverlayAsked = true
        Task { await openOverlay() }
    }

    // The overlay drew its presentations in `regions`: the app is told what it shows, as a page's overlay tells it.
    private func drew(_ regions: [CGRect]) {
        drawn = overlay.placed.isEmpty ? [] : regions
        guard overlaySource != nil, !isClosed else { return }
        let told: [JSONValue] = drawn.map { rect in
            .object([
                "x": .number(rect.origin.x),
                "y": .number(rect.origin.y),
                "width": .number(rect.size.width),
                "height": .number(rect.size.height)
            ])
        }
        let state: [JSONName: JSONValue] = [
            "shows": .bool(!drawn.isEmpty),
            "focused": .bool(false),
            "regions": .array(told),
            "materials": .array([]),
            "id": .number(Double(id))
        ]
        try? handle.tell(Channels.ShellOverlay.state, state)
    }

    // Its overlay, asked of the app and drawn on the surface it answers.
    private func openOverlay() async {
        guard let carrier else { return }
        do {
            let answer = try await handle.ask(Channels.ShellOverlay.open, ["id": .number(Double(id))])
            guard !isClosed, case let .object(members) = answer, case let .number(number)? = members["surface"]
            else { return }
            let surface = Int(number)
            overlaySurface = surface
            overlaySource = Self.source(
                id: surface,
                content: overlayContent,
                carrier: carrier,
                overlay: nil,
                handle: handle
            )
            onOverlay?(surface)
            drew(drawn)
        } catch {
            log("window \(id) overlay not opened: \(error)")
        }
    }
}
