//
//  SurfaceView.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import Deck
import DeckitNative
import DeckitSystem
import DeckitWeb

// The content of a window whose page lays none of its own: what the page's carrier last showed for the surface `id`,
// put on a plain layer each time it changes, and pictured by the carrier. Each layout and change of backing tells
// `sized` its size in points and its scale; closed with the window, what the holder keeps for it is dropped. The
// machine's pointer, wheel and keyboard on it, and what a seat puts into it, go to `onInput` in its points with the
// seat, which answers whether the content took it; a key down it did not take goes to `onUnhandled`. It is read as a
// page is, by what `onRead` answers a reader's call with.
@MainActor
public final class SurfaceView: OverlaySurface, ReadPage {
    // MARK: - Property
    public var view: NSView { layerView }
    public var inputRegion: [CGRect]?
    public private(set) var isClosed = false
    public var onInput: ((JSONValue, String) async -> Bool)?
    public var onUnhandled: ((NSEvent) -> Void)?
    public var onRead: ((String) async -> JSONValue?)?
    // The pid of the process that draws it, nil before one is known.
    public var drawer: pid_t? { carrier?.drawer }
    // Whether a layer context shows it, which the app has no picture of.
    public var isLayered: Bool { (carrier as? Layers)?.context(of: id) != nil }

    private let id: Int
    private let carrier: (any SurfaceCarrier)?
    private let layerView = SurfaceLayerView()
    private var told: CGSize?
    private var toldScale: CGFloat?
    private static let modifiers: [String: NSEvent.ModifierFlags] = [
        "alt": .option, "control": .control, "meta": .command, "shift": .shift
    ]
    // How far a turn of a wheel that turns by lines goes for each line, in points.
    private static let line: CGFloat = 10
    private static let pointers: [NSEvent.EventType: String] = [
        .leftMouseDown: "down", .rightMouseDown: "down", .otherMouseDown: "down",
        .leftMouseUp: "up", .rightMouseUp: "up", .otherMouseUp: "up",
        .leftMouseDragged: "drag", .rightMouseDragged: "drag", .otherMouseDragged: "drag", .mouseMoved: "move"
    ]

    // MARK: - Initializer
    public init(id: Int, carrier: (any SurfaceCarrier)?, sized: @escaping (CGSize, CGFloat) -> Void) {
        self.id = id
        self.carrier = carrier
        layerView.onLaid = { [weak self] size, scale in
            guard let self, !isClosed, size.width > 0, size.height > 0 else { return }
            guard size != told || scale != toldScale else { return }
            told = size
            toldScale = scale
            sized(size, scale)
        }
        layerView.onInput = { [weak self] event in self?.take(event, seat: Desktop.local) }
        carrier?.watch(id) { [weak self] in self?.show() }
        show()
    }

    // MARK: - Public
    public func picture() async -> CGImage? {
        carrier?.picture(of: id, size: layerView.bounds.size, scale: layerView.window?.backingScaleFactor ?? 2)
    }

    // `put`, put by `seat`, as the machine's would be: each key down made is handed to `putting` first.
    public func put(_ put: Put, seat: String, putting: (NSEvent) -> Void) throws {
        guard let window = layerView.window else { throw CallError("the surface \(id) is shown in no window") }
        switch put {
        case let .pointer(pointer):
            if let delta = pointer.scroll { return turned(by: delta, at: pointer.point, seat: seat) }
            let location = layerView.convert(pointer.point, to: nil)
            guard let made = pointer.event(at: location, window: window.windowNumber) else { return }
            take(made, seat: seat)

        case let .key(key):
            guard let made = key.event(window: window.windowNumber), made.type != .flagsChanged else { return }
            if made.type == .keyDown { putting(made) }
            take(made, seat: seat)

        case let .text(.insert(text)):
            send(.object(["type": .string("text"), "text": .string(text)]), seat: seat, key: nil)

        default:
            break
        }
    }

    public func reader(_ call: String) async -> JSONValue? {
        guard !isClosed, let onRead else { return nil }
        return await onRead(call)
    }

    public func close() {
        guard !isClosed else { return }
        isClosed = true
        carrier?.drop(id)
        layerView.clear()
    }

    // The button of the pointer's `event` is, numbered as a seat and the web number it: 0 the primary, 1 the middle,
    // 2 the secondary, and those past the middle as the machine numbers them, by the kind of the event, as one made
    // for a seat numbers none.
    static func button(of event: NSEvent) -> Int {
        switch event.type {
        case .leftMouseDown, .leftMouseUp, .leftMouseDragged: 0
        case .rightMouseDown, .rightMouseUp, .rightMouseDragged: 2
        case .otherMouseDown, .otherMouseUp, .otherMouseDragged: event.buttonNumber > 2 ? event.buttonNumber : 1
        default: 0
        }
    }

    // MARK: - Private
    private func take(_ event: NSEvent, seat: String) {
        let modifiers = Self.modifiers.filter { event.modifierFlags.contains($0.value) }.keys.sorted()
        var told: [JSONName: JSONValue] = ["modifiers": .array(modifiers.map(JSONValue.string))]
        switch event.type {
        case .scrollWheel:
            let point = layerView.convert(event.locationInWindow, from: nil)
            let line = event.hasPreciseScrollingDeltas ? 1 : Self.line
            return turned(
                by: CGVector(dx: -event.scrollingDeltaX * line, dy: -event.scrollingDeltaY * line),
                at: point,
                seat: seat,
                modifiers: modifiers
            )

        case .keyDown, .keyUp:
            told["type"] = .string(event.type == .keyDown ? "keyDown" : "keyUp")
            told["code"] = .number(Double(event.keyCode))
            told["characters"] = .string(event.characters ?? "")
            told["repeat"] = .bool(event.isARepeat)

        default:
            guard let type = Self.pointers[event.type] else { return }
            let point = layerView.convert(event.locationInWindow, from: nil)
            told["type"] = .string(type)
            told["x"] = .number(Double(point.x))
            told["y"] = .number(Double(point.y))
            told["button"] = .number(Double(Self.button(of: event)))
            told["count"] = .number(Double(event.clickCount))
        }
        send(.object(told), seat: seat, key: event.type == .keyDown ? event : nil)
    }

    // A turn of the wheel by `delta`, down and to the right, at `point`, sent to the content for `seat`.
    private func turned(by delta: CGVector, at point: CGPoint, seat: String, modifiers: [String] = []) {
        let told: JSONValue = .object([
            "type": .string("scroll"),
            "x": .number(Double(point.x)),
            "y": .number(Double(point.y)),
            "deltaX": .number(Double(delta.dx)),
            "deltaY": .number(Double(delta.dy)),
            "modifiers": .array(modifiers.map(JSONValue.string))
        ])
        send(told, seat: seat, key: nil)
    }

    // `told` sent to the content for `seat`; `key`, a key down, goes on to `onUnhandled` once the content did not take
    // it.
    private func send(_ told: JSONValue, seat: String, key: NSEvent?) {
        guard !isClosed, let onInput else { return }
        Task { [weak self] in
            let taken = await onInput(told, seat)
            guard let key, !taken else { return }
            self?.onUnhandled?(key)
        }
    }

    private func show() {
        guard !isClosed else { return }
        layerView.show { [carrier, id] layer in carrier?.show(id, on: layer) }
    }
}
