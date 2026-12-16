//
//  SurfaceView.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import IOSurface
import Deck
import DeckitSystem
import DeckitWeb

// The content of a window whose page lays none of its own: the IOSurface its process last told ready for the surface
// `id`, held by the page's frames carrier (`holder`), shown on a plain layer each time it changes. Each layout and
// change of backing tells `sized` its size in points and its scale; closed with the window, what the holder keeps for
// it is dropped. The machine's pointer and keyboard on it, and what a seat puts into it, go to `onInput` in its points
// with the seat, which answers whether the content took it; a key down it did not take goes to `onUnhandled`. It is
// read as a page is, by what `onRead` answers a reader's call with.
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
    public var drawer: pid_t? { holder?.drawer }

    private let id: Int
    private let holder: (any SurfaceHolder)?
    private let layerView = SurfaceLayerView()
    private var told: CGSize?
    private var toldScale: CGFloat?
    private static let modifiers: [String: NSEvent.ModifierFlags] = [
        "alt": .option, "control": .control, "meta": .command, "shift": .shift
    ]
    private static let pointers: [NSEvent.EventType: String] = [
        .leftMouseDown: "down", .rightMouseDown: "down", .otherMouseDown: "down",
        .leftMouseUp: "up", .rightMouseUp: "up", .otherMouseUp: "up",
        .leftMouseDragged: "drag", .rightMouseDragged: "drag", .otherMouseDragged: "drag", .mouseMoved: "move"
    ]

    // MARK: - Initializer
    public init(id: Int, holder: (any SurfaceHolder)?, sized: @escaping (CGSize, CGFloat) -> Void) {
        self.id = id
        self.holder = holder
        layerView.onLaid = { [weak self] size, scale in
            guard let self, !isClosed, size.width > 0, size.height > 0 else { return }
            guard size != told || scale != toldScale else { return }
            told = size
            toldScale = scale
            sized(size, scale)
        }
        layerView.onInput = { [weak self] event in self?.take(event, seat: Desktop.local) }
        holder?.watch(id) { [weak self] in self?.show() }
        show()
    }

    // MARK: - Public
    public func picture() async -> CGImage? {
        guard let surface = holder?.surface(of: id) else { return nil }
        return Self.image(of: surface)
    }

    // `put`, put by `seat`, as the machine's would be: each key down made is handed to `putting` first.
    public func put(_ put: Put, seat: String, putting: (NSEvent) -> Void) throws {
        guard let window = layerView.window else { throw CallError("the surface \(id) is shown in no window") }
        switch put {
        case let .pointer(pointer):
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
        holder?.drop(id)
        layerView.show(nil)
    }

    // MARK: - Private
    private func take(_ event: NSEvent, seat: String) {
        let modifiers = Self.modifiers.filter { event.modifierFlags.contains($0.value) }.keys.sorted()
        var told: [JSONName: JSONValue] = ["modifiers": .array(modifiers.map(JSONValue.string))]
        switch event.type {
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
            told["button"] = .number(Double(event.buttonNumber))
            told["count"] = .number(Double(event.clickCount))
        }
        send(.object(told), seat: seat, key: event.type == .keyDown ? event : nil)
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
        layerView.show(holder?.surface(of: id))
    }

    // A copy of the BGRA pixels of `surface`.
    private static func image(of surface: IOSurfaceRef) -> CGImage? {
        IOSurfaceLock(surface, .readOnly, nil)
        defer { IOSurfaceUnlock(surface, .readOnly, nil) }
        let width = IOSurfaceGetWidth(surface)
        let height = IOSurfaceGetHeight(surface)
        let stride = IOSurfaceGetBytesPerRow(surface)
        let data = Data(bytes: IOSurfaceGetBaseAddress(surface), count: stride * height)
        guard let provider = CGDataProvider(data: data as CFData),
            let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }

        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: stride,
            space: space,
            bitmapInfo: CGBitmapInfo(
                rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            ),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}
