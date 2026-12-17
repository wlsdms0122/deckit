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
// `isKey` and `room`, the room a panel window in the bar has, are as the app last told them.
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
    private unowned let handle: DeckitHandle
    private var source: SurfaceSource?

    // MARK: - Initializer
    init(id: Int, title: String, content: WindowContent, handle: DeckitHandle, carrier: (any SurfaceCarrier)?) {
        self.id = id
        self.title = title
        self.handle = handle
        source = carrier.map { carrier in
            SurfaceSource(id: id, content: content, carrier: carrier) { [weak handle] key, count in
                let reading: JSONValue = .object(["key": .string(key), "count": .number(Double(count))])
                try? handle?.tell(Channels.ShellSurface.reading, ["id": .number(Double(id)), "reading": reading])
            }
        }
        if let context = source?.context {
            let shown: [JSONName: JSONValue] = [
                "id": .number(Double(id)),
                "carrier": .string(SurfaceLayers.carrier),
                "context": .number(Double(context))
            ]
            try? handle.tell(Channels.ShellSurface.show, shown)
        }
    }

    // MARK: - Lifecycle
    // The app told it closed: it resigns key and disappears first where it was key or shown.
    func closed() {
        guard !isClosed else { return }
        isClosed = true
        source?.end()
        source = nil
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

    // The app laid its surface at `width` by `height` points times `scale`.
    func sized(width: Double, height: Double, scale: Double) throws {
        guard let source, !isClosed else { return log("surface \(id) sized with no carrier") }
        try source.sized(width: width, height: height, scale: scale)
    }

    // An event of the pointer or keyboard the app put into its content: whether a key down was taken.
    func input(_ event: [JSONName: JSONValue]) -> Bool {
        guard let source, !isClosed else { return false }
        return source.input(event)
    }

    // What the reader of its content answers `call`, one of a page reader's calls; nil where nothing reads it.
    func read(_ call: String) -> JSONValue? {
        guard let source, !isClosed else { return nil }
        return source.reading?.answer(call)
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
}
