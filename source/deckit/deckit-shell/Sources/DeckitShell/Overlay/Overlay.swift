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
// the document `name` beside itself, `onOpen(surface)` told as it does: false for a page that may open none.
@MainActor
public final class Overlay {
    // MARK: - Property
    public typealias AllowSurface = (any Page, String, @escaping (any OverlaySurface) -> Void) -> Bool

    // The document of the page's that takes its keyboard back from its overlay.
    public var keyboardOf: (any Page) -> AnyObject = { $0 }
    // A page that asks for its overlay is taken.
    var took: (any Page) -> Void = { _ in }

    // The document a page opens beside itself for its overlay, by this name.
    static let name = "deckit-overlay"

    // What a page's overlay holds, once the page asked for it.
    private final class Held {
        weak var page: (any Page)?
        var surface: (any OverlaySurface)?
        var shows = false
        var focused = false
        var regions: [Rect] = []
        var materials: [Glass] = []
        var told: Rect?

        init(page: any Page) {
            self.page = page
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
        try channels.answer(Channels.ShellOverlay.open) { [weak self] _, page in
            guard let self else { throw CallError("the shell has ended") }
            return .string(try open(page))
        }
        try channels.hear(Channels.ShellOverlay.state) { [weak self] payload, page in
            self?.setState(page, .object(payload))
        }
        try channels.hear(Channels.ShellOverlay.take) { [weak self] _, page in
            self?.take(page)
        }
    }

    // `layers`, and over them the overlay of each page laid that shows anything, at the page's rect and cut to its
    // clip, or uncut at its spread, a wider rect on the stage (`spreads`, by page), taking the pointer where it draws
    // what takes it, each over the materials of what it draws as glass, cut to it, each at the opacity it told. Each
    // page laid with an overlay hears where that is.
    public func withOverlays(_ layers: [Stage.Layer], spreads: [ObjectIdentifier: Rect] = [:]) -> [Stage.Layer] {
        let over = layers.flatMap { layer -> [Stage.Layer] in
            guard case let .page(page, rect, clip, _, _, _) = layer else { return [] }
            let spread = spreads[ObjectIdentifier(page)]
            let at = spread ?? rect
            tellFrame(page, Rect(x: at.x - rect.x, y: at.y - rect.y, width: at.width, height: at.height))
            guard let held = overlays[ObjectIdentifier(page)], let surface = shown(held) else { return [] }
            let glass = held.materials.compactMap { glass in Self.material(glass, in: at) }

            return glass + [.page(surface, rect: at, clip: spread == nil ? clip : nil, input: held.regions)]
        }

        return layers + over
    }

    // The overlay `page` presents, while it is shown; or nil.
    public func surfaceOver(_ page: AnyObject) -> (any OverlaySurface)? {
        overlays[ObjectIdentifier(page)].flatMap(shown)
    }

    // The page `page` is: itself, or the page whose overlay it is.
    public func ownerOf(_ page: AnyObject) -> AnyObject {
        guard let owner = overlays.values.first(where: { $0.surface === page })?.page else { return page }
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
    // opened, by its name, and draws it anew; a page that went takes its overlay with it.
    private func open(_ page: any Page) throws -> String {
        took(page)
        let key = ObjectIdentifier(page)
        let was = overlays[key]
        let held = was ?? Held(page: page)
        overlays[key] = held
        guard allowSurface(page, Self.name, { [weak self, weak held] surface in
            guard let self, let held, overlays[key] === held else { return surface.close() }
            held.surface = surface
        }) else {
            overlays[key] = was
            throw CallError("[deckit] an overlay is for a page the shell draws in")
        }
        setState(page, .object([:]))
        held.told = nil
        channels?.whenEnds(page) { [weak self, weak held] ending in
            guard let self, let held, overlays[key] === held else { return }
            setState(page, .object([:]))
            guard ending != .replaced else { return }
            overlays[key] = nil
            held.surface?.close()
        }

        return Self.name
    }

    private func setState(_ page: any Page, _ state: JSONValue) {
        guard let held = overlays[ObjectIdentifier(page)] else { return }
        let was = (held.shows, held.regions, held.materials)
        held.shows = state["shows"] == .bool(true)
        held.focused = state["focused"] == .bool(true)
        held.regions = Self.items(state["regions"]).compactMap(Self.rect)
        held.materials = Self.items(state["materials"]).compactMap(Self.glass)
        if was != (held.shows, held.regions, held.materials) { tell(page) }
        giveBack(page, held)
    }

    // The keyboard the page has, or the document of its that takes it back, goes to its overlay, for an element
    // focused there.
    private func take(_ page: any Page) {
        guard let held = overlays[ObjectIdentifier(page)], let surface = shown(held),
            [page as AnyObject, keyboardOf(page)].contains(where: Self.holdsKeyboard)
        else { return }
        Self.focus(surface)
    }

    // An overlay with the keyboard while no element drawn in it holds the focus, as one pressed where nothing takes
    // it, gives it back: the overlay tells what it holds after each press.
    private func giveBack(_ page: any Page, _ held: Held) {
        guard !(held.shows && held.focused), let surface = held.surface, !surface.isClosed,
            Self.holdsKeyboard(surface)
        else { return }
        Self.focus(keyboardOf(page))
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
        try? channels?.tell(owner, on: Channels.ShellOverlay.frame, .object([
            "x": .number(frame.x), "y": .number(frame.y), "width": .number(frame.width), "height": .number(frame.height)
        ]))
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
