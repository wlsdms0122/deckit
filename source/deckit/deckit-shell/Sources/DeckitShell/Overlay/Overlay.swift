//
//  Overlay.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Deck
import DeckitWire
import DeckitSystem

// The overlay over each page the shell draws in: a document the page opens beside itself, where the kit draws the
// page's layers, so they are over everything laid with the page. Whatever lays the page lays its overlay at the same
// rect, or at a wider one it names, over all it lays while the overlay shows anything (`withOverlays`), with a
// material just under it where what it draws is glass, at the opacity that is drawn at, and what asks whose a page is
// asks `ownerOf`. The page hears where its overlay is laid, from its own top left. It takes the pointer where it draws
// what takes it. It has the keyboard as the page gives it for an element focused there, and gives it back to
// `keyboardOf(page)` once no element drawn in it holds the focus. `allowSurface(page, name, onOpen)` lets a page open
// the document `name` beside itself, `onOpen(surface)` told as it does: false for a page that may open none. A page
// that lays no content of its own asks for the overlay of its window `id`'s content (`contentOf`), keyed, laid and read
// by that content as a page's is by the page, the keyboard given back to that content.
@MainActor
public final class Overlay {
    // MARK: - Property
    public typealias AllowSurface = (any Page, String, @escaping (any OverlaySurface) -> Void) -> Bool

    // The document of the page's that takes its keyboard back from its overlay.
    public var keyboardOf: (any Page) -> AnyObject = { $0 }
    // A page that asks for its overlay is taken.
    var took: (any Page) -> Void = { _ in }
    // The content of a page's window `id`, for a page that lays none of its own, and the overlay drawn for it.
    public var contentOf: (any Page, Int) -> ContentOverlay? = { _, _ in nil }

    // The document a page opens beside itself for its overlay, by this name.
    static let name = "deckit-overlay"

    // What a page's overlay holds, once the page asked for it.
    private final class Held {
        weak var page: (any Page)?
        weak var laid: AnyObject?
        let id: Int?
        var surface: (any OverlaySurface)?
        var shows = false
        var focused = false
        var regions: [Rect] = []
        var materials: [Glass] = []
        var told: Rect?

        init(page: any Page, laid: AnyObject, id: Int?) {
            self.page = page
            self.laid = laid
            self.id = id
        }
    }

    // What an overlay draws as glass, from its top left.
    private struct Glass: Equatable {
        var material: StageModel.Material
        var rect: Rect
        var cornerRadius: Double
        var opacity: Double
    }

    private let allowSurface: AllowSurface
    private var channels: LayerChannels?
    private var overlays: [ObjectIdentifier: Held] = [:]
    private var listeners: [Int: (AnyObject) -> Void] = [:]
    private var listened = 0

    // MARK: - Initializer
    public init(allowSurface: @escaping AllowSurface) {
        self.allowSurface = allowSurface
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        try channels.answer(Channels.ShellOverlay.open) { [weak self] payload, page in
            guard let self else { throw CallError("the shell has ended") }
            return try open(page, Self.id(of: payload))
        }
        try channels.hear(Channels.ShellOverlay.state) { [weak self] payload, page in
            guard let self, let held = held(page, Self.id(of: payload)) else { return }
            setState(held, .object(payload))
        }
        try channels.hear(Channels.ShellOverlay.take) { [weak self] payload, page in
            guard let self, let held = held(page, Self.id(of: payload)) else { return }
            take(held)
        }
    }

    // `layers`, and over them the overlay of each page laid that shows anything, at the page's rect and cut to its
    // clip, or uncut at its spread, a wider rect on the stage (`spreads`, by page), taking the pointer where it draws
    // what takes it, each over the materials of what it draws as glass, cut to it, each at the opacity it told; the
    // overlay of a page laid unseen is laid unseen, without glass, taking no pointer. Each page laid with an overlay
    // hears where that is.
    public func withOverlays(_ layers: [Stage.Layer], spreads: [ObjectIdentifier: Rect] = [:]) -> [Stage.Layer] {
        let over = layers.flatMap { layer -> [Stage.Layer] in
            guard case let .page(page, rect, clip, _, opacity, _) = layer else { return [] }
            let spread = spreads[ObjectIdentifier(page)]
            let at = spread ?? rect
            tellFrame(page, Rect(x: at.x - rect.x, y: at.y - rect.y, width: at.width, height: at.height))
            guard let held = overlays[ObjectIdentifier(page)], let surface = shown(held) else { return [] }
            let cut = spread == nil ? clip : nil
            guard opacity > 0 else { return [.page(surface, rect: at, clip: cut, input: [], opacity: 0)] }
            let glass = held.materials.compactMap { glass in Self.material(glass, in: at) }

            return glass + [.page(surface, rect: at, clip: cut, input: held.regions)]
        }

        return layers + over
    }

    // The overlay `page` presents, while it is shown; or nil.
    public func surfaceOver(_ page: AnyObject) -> (any OverlaySurface)? {
        overlays[ObjectIdentifier(page)].flatMap(shown)
    }

    // The page `page` is: itself, or the page or content whose overlay it is.
    public func ownerOf(_ page: AnyObject) -> AnyObject {
        guard let owner = overlays.values.first(where: { $0.surface === page })?.laid else { return page }
        return owner
    }

    // `listener(page)` hears `page`'s overlay change how it is laid: answers its off.
    public func onChange(_ listener: @escaping (AnyObject) -> Void) -> () -> Void {
        listened += 1
        let key = listened
        listeners[key] = listener

        return { [weak self] in self?.listeners[key] = nil }
    }

    // MARK: - Private
    // Each document of the page asks as it starts. One loaded again in its place finds the overlay the last one
    // opened, by its name, and draws it anew; a page that went takes its overlay with it. Answers `{ name }`, with
    // `surface`, the id of the surface it is drawn in, for a content's.
    private func open(_ page: any Page, _ id: Int?) throws -> JSONValue {
        took(page)
        let content = try id.map { id in
            guard let content = contentOf(page, id) else {
                throw CallError("[deckit] no content of the page's is \(id)")
            }
            return content
        }
        let laid: AnyObject = content?.content ?? page
        let key = ObjectIdentifier(laid)
        let was = overlays[key]
        let held = was ?? Held(page: page, laid: laid, id: id)
        overlays[key] = held
        let onOpen = { [weak self, weak held] (surface: any OverlaySurface) in
            guard let self, let held, overlays[key] === held else { return surface.close() }
            held.surface = surface
        }
        if let content {
            onOpen(content.open())
        } else if !allowSurface(page, Self.name, onOpen) {
            overlays[key] = was
            throw CallError("[deckit] an overlay is for a page the shell draws in")
        }
        setState(held, .object([:]))
        held.told = nil
        channels?.whenEnds(page) { [weak self, weak held] ending in
            guard let self, let held, overlays[key] === held else { return }
            setState(held, .object([:]))
            guard ending != .replaced else { return }
            overlays[key] = nil
            held.surface?.close()
        }

        guard let content else { return .object(["name": .string(Self.name)]) }
        return .object(["name": .string(Self.name), "surface": .number(Double(content.id))])
    }

    // The overlay `page` asked for, of its window `id`'s content where it named one.
    private func held(_ page: any Page, _ id: Int?) -> Held? {
        overlays.values.first { held in held.page === page && held.id == id }
    }

    private func setState(_ held: Held, _ state: JSONValue) {
        let was = (held.shows, held.regions, held.materials)
        held.shows = state["shows"] == .bool(true)
        held.focused = state["focused"] == .bool(true)
        held.regions = Self.items(state["regions"]).compactMap(Self.rect)
        held.materials = Self.items(state["materials"]).compactMap(Self.glass)
        if was != (held.shows, held.regions, held.materials), let laid = held.laid { tell(laid) }
        giveBack(held)
    }

    // The keyboard the page or content has, or the document that takes it back, goes to its overlay, for an element
    // focused there.
    private func take(_ held: Held) {
        let holders = [held.laid, keyboard(held)].compactMap { $0 }
        guard let surface = shown(held), holders.contains(where: Self.holdsKeyboard) else { return }
        Self.focus(surface)
    }

    // An overlay with the keyboard while no element drawn in it holds the focus, as one pressed where nothing takes
    // it, gives it back: the overlay tells what it holds after each press.
    private func giveBack(_ held: Held) {
        guard !(held.shows && held.focused), let surface = held.surface, !surface.isClosed,
            Self.holdsKeyboard(surface), let keyboard = keyboard(held)
        else { return }
        Self.focus(keyboard)
    }

    // What takes the keyboard back from an overlay: the content it is over, or the page's document that does.
    private func keyboard(_ held: Held) -> AnyObject? {
        guard held.id == nil else { return held.laid }
        return held.page.map(keyboardOf)
    }

    // The overlay to lay over a page, while it shows anything, or nil.
    private func shown(_ held: Held) -> (any OverlaySurface)? {
        guard held.shows, let surface = held.surface, !surface.isClosed else { return nil }
        return surface
    }

    // `page` hears where its overlay is laid, from its own top left, as that changes.
    private func tellFrame(_ page: AnyObject, _ frame: Rect) {
        guard let held = overlays[ObjectIdentifier(page)], held.told != frame, let owner = held.page else { return }
        held.told = frame
        var told: [JSONName: JSONValue] = [
            "x": .number(frame.x), "y": .number(frame.y), "width": .number(frame.width), "height": .number(frame.height)
        ]
        if let id = held.id { told["id"] = .number(Double(id)) }
        try? channels?.tell(owner, on: Channels.ShellOverlay.frame, .object(told))
    }

    private func tell(_ page: AnyObject) {
        for listener in listeners.values { listener(page) }
    }

    // Whether the keyboard of the window `page` is laid in is in it.
    private static func holdsKeyboard(_ page: AnyObject) -> Bool {
        guard let view = (page as? any StagePage)?.view, let responder = view.window?.firstResponder as? NSView
        else { return false }

        return responder.isDescendant(of: view)
    }

    private static func focus(_ page: AnyObject) {
        guard let view = (page as? any StagePage)?.view else { return }
        view.window?.makeFirstResponder(view)
    }

    // The window a page that lays no content of its own named, or nil.
    private static func id(of payload: [JSONName: JSONValue]) -> Int? {
        payload["id"]?.finite.map { Int($0) }
    }

    private static func items(_ value: JSONValue?) -> [JSONValue] {
        guard case let .array(items) = value else { return [] }
        return items
    }

    // A rect a page told, as numbers, or nil.
    private static func rect(_ told: JSONValue) -> Rect? {
        guard let x = told["x"]?.finite, let y = told["y"]?.finite, let width = told["width"]?.finite,
            let height = told["height"]?.finite
        else { return nil }

        return Rect(x: x, y: y, width: width, height: height)
    }

    // A material a page told, as a material the stage draws, a rect, a radius and an opacity, 0 to 1, 1 where it told
    // none, or nil.
    private static func glass(_ told: JSONValue) -> Glass? {
        guard let material = told["material"]?.string.flatMap(StageModel.Material.init(rawValue:)),
            let rect = rect(told)
        else { return nil }

        return Glass(
            material: material,
            rect: rect,
            cornerRadius: max(0, told["cornerRadius"]?.finite ?? 0),
            opacity: min(1, max(0, told["opacity"]?.finite ?? 1))
        )
    }

    // The material of an overlay laid at `at`, on the stage and cut to `at`, or nil where nothing of it is in it.
    private static func material(_ glass: Glass, in at: Rect) -> Stage.Layer? {
        let x = max(at.x, at.x + glass.rect.x)
        let y = max(at.y, at.y + glass.rect.y)
        let right = min(at.x + at.width, at.x + glass.rect.x + glass.rect.width)
        let bottom = min(at.y + at.height, at.y + glass.rect.y + glass.rect.height)
        guard right > x, bottom > y else { return nil }

        return .material(
            glass.material,
            rect: Rect(x: x, y: y, width: right - x, height: bottom - y),
            cornerRadius: glass.cornerRadius,
            opacity: glass.opacity
        )
    }
}
