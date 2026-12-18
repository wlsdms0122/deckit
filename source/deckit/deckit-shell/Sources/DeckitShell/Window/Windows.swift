//
//  Windows.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Deck
import DeckitWire
import DeckitSystem
import DeckitWeb
import DeckitNative

// The windows mods open, each a run's, on the desktop: a window's content is a document its mod's page opens beside
// itself by the name the open answers (`allowSurface`), or for a page that lays no content of its own a surface the
// shell makes, and it closes with the page's document. One window of a name per run: opening the one open orders it
// front. Each page is told of its windows as they change, and of each it had that closed, unless the page is what
// went. A web page a mod's page shows apart is shown in a window of the mod's too, which no page is told of. One it
// lays in its page is of the window whose content it is laid over.
@MainActor
public final class Windows {
    // MARK: - Property
    // The size a window opens at where its mod gives none, and the size of a web page shown apart.
    static let size = Size(width: 720, height: 480)
    static let apartSize = Size(width: 520, height: 700)

    private final class Held {
        let id: Int
        weak var page: (any Page)?
        let name: String
        var surface: (any OverlaySurface)?
        var overlay: (any OverlaySurface)?
        var overlayId: Int?

        init(id: Int, page: any Page, name: String) {
            self.id = id
            self.page = page
            self.name = name
        }
    }

    // The web pages mods' pages lay in themselves (WebPages): the mod's page that shows one, and where one shows, the
    // page it is laid over and its rect there; nil where it is no such page or shows nowhere.
    var pageFor: (any Page) -> (any Page)? = { _ in nil }
    var placeOf: (any Page) -> (over: AnyObject, frame: Rect)? = { _ in nil }
    // A page that opens a window is taken.
    var took: (any Page) -> Void = { _ in }
    // A key down a surface's content did not take.
    var unhandled: (NSEvent) -> Void = { _ in }
    // The count the reader of a surface's content sealed, with the key of its reading.
    var sealed: (any ReadPage, String, Int) -> Void = { _, _, _ in }

    private let desktop: Desktop
    private let allowSurface: Overlay.AllowSurface
    private let modOf: (any Page) -> String?
    private var channels: LayerChannels?
    private var windows: [Int: Held] = [:]
    private var aparts: [Int: (apart: WebApart, content: ApartContent)] = [:] // the web pages shown apart, by window
    private var heard: Set<ObjectIdentifier> = [] // the pages whose end closes their windows
    private var count = 0

    // MARK: - Initializer
    // `modOf(page)`: the mod whose page it is, or nil for a page of no mod's.
    public init(
        desktop: Desktop,
        allowSurface: @escaping Overlay.AllowSurface,
        modOf: @escaping (any Page) -> String?
    ) {
        self.desktop = desktop
        self.allowSurface = allowSurface
        self.modOf = modOf
    }

    // MARK: - Public
    // The surface views the windows of pages that lay no content of their own show, by their windows' surface names.
    var surfaceViews: [String: SurfaceView] {
        Dictionary(uniqueKeysWithValues: windows.compactMap { id, held in
            (held.surface as? SurfaceView).map { (Self.surfaceName(id), $0) }
        })
    }

    // The surface view the window `id` of `page`'s shows, nil for a window of another page's or one laying its own
    // content.
    func content(of page: any Page, window id: Int) -> SurfaceView? {
        guard let held = windows[id], held.page === page else { return nil }

        return held.surface as? SurfaceView
    }

    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        desktop.onState = { [weak self] id, state in self?.tell(id, state) }
        desktop.onCloseAsked = { [weak self] id in self?.close(id) }
        try channels.answer(Channels.ShellWindow.open) { [weak self] payload, page in
            guard let self else { throw CallError("the shell has ended") }
            return try open(page, .object(payload))
        }
        let heard: [(Channel, (Int, JSONValue) -> Void)] = [
            (Channels.ShellWindow.close, { [weak self] id, _ in self?.close(id) }),
            (Channels.ShellWindow.minimize, { [weak self] id, _ in self?.desktop.minimize(id) }),
            (Channels.ShellWindow.zoom, { [weak self] id, _ in self?.desktop.zoom(id) }),
            (Channels.ShellWindow.orderFront, { [weak self] id, _ in self?.desktop.orderFront(id, activates: false) }),
            (Channels.ShellWindow.makeKeyAndOrderFront, { [weak self] id, _ in self?.desktop.orderFront(id) }),
            (Channels.ShellWindow.toggle, { [weak self] id, _ in self?.desktop.toggle(id) }),
            (Channels.ShellWindow.resize, { [weak self] id, told in self?.resize(id, told) }),
            (Channels.ShellWindow.move, { [weak self] id, told in self?.move(id, told) }),
            (Channels.ShellWindow.doubleClick, { [weak self] id, _ in self?.desktop.doubleClick(id) }),
            (Channels.ShellWindow.setTitle, { [weak self] id, told in
                self?.desktop.setTitle(id, told["title"]?.string ?? "")
            }),
            (Channels.ShellSurface.reading, { [weak self] id, told in
                guard let self, let surface = windows[id]?.surface as? SurfaceView,
                    let key = told["reading"]?["key"]?.string,
                    let count = told["reading"]?["count"]?.finite
                else { return }
                sealed(surface, key, Int(count))
            }),
            (Channels.ShellSurface.show, { [weak self] id, told in
                guard let layers = (self?.windows[id]?.page as? any FramesPage)?.layers,
                    told["carrier"]?.string == Layers.name,
                    let context = told["context"]?.finite.flatMap({ UInt32(exactly: $0) })
                else { return }
                layers.shown(id, context: context)
            }),
            // An overlay window is on no stage of the desktop's: the desktop keeps no anchors of it.
            (Channels.ShellWindow.setAnchors, { [weak self] id, told in
                guard let held = told["anchors"].flatMap(Anchor.heldTo) else { return }
                self?.desktop.setAnchors(id, held)
            })
        ]
        for (channel, handler) in heard {
            try channels.hear(channel) { [weak self] payload, page in
                guard let id = payload["id"]?.finite.map(Int.init), self?.windows[id]?.page === page else { return }
                handler(id, .object(payload))
            }
        }
    }

    // A web page apart in a normal window of the mod whose page shows it, with no name, titled as asked, Self.apartSize
    // big under the title bar the shell draws, key where its mod may activate. Closed, it closes the web page, and the
    // web page closed closes it; a press in the web page is a press in it. One of no mod's page is closed.
    func show(_ apart: WebApart) {
        guard let page = apart.embedder, let mod = modOf(page) else { return apart.close() }
        let id = next()
        let content = ApartContent(apart.view)
        aparts[id] = (apart, content)
        apart.closed = { [weak self] in self?.close(id) }
        apart.pressed = { [weak self] in self?.desktop.press(id) }
        apart.retitled = { [weak self] title in self?.desktop.setTitle(id, title) }
        let bar = Layout.Bar(style: .titled)
        desktop.open(
            id,
            mod: mod,
            name: nil,
            page: page as? any StagePage,
            size: Layout.framedSize(Self.apartSize, bar: bar),
            minimum: Size(width: 0, height: 0),
            bar: bar,
            title: apart.title,
            activates: true
        )
        desktop.setContent(id, content)
    }

    // The normal window whose content `page` is, or that shows it as a web page apart, or whose content it is laid
    // over with its rect there; or nil.
    func windowOf(_ page: any Page) -> (id: Int, rect: Rect?)? {
        let place = placeOf(page)
        let held = place?.over ?? page
        let id = windows.values.first { $0.surface === held }?.id ?? aparts.first { $0.value.apart.page === page }?.key
        return id.map { id in (id, place?.frame) }
    }

    // A press in `page` is a press on its window, or in its panel window where the window is one.
    func pressed(_ page: any Page) {
        guard let window = windowOf(page) else { return }
        if desktop.panel(window.id) != nil {
            desktop.pressPanel(window.id)
        } else {
            desktop.press(window.id)
        }
    }

    // Whose a page that asks a dialog is: the mod whose page shows it as a web page, apart or laid in it, or the mod
    // of the window whose content it is; or nil for any other page.
    func whose(_ page: any Page) -> PageOwner? {
        let apart = aparts.values.first { $0.apart.page === page }?.apart
        if let shows = apart?.embedder ?? pageFor(page) {
            return modOf(shows).map { mod in PageOwner(mod: mod, web: true) }
        }
        let held = windows.values.first { $0.surface === page as AnyObject }
        return held?.page.flatMap(modOf).map { mod in PageOwner(mod: mod, web: false) }
    }

    // The content of the page's window `id` the shell made, and its overlay, a surface of its own id given as a
    // window's is, made once and closed with the window; nil where the page has no such window.
    func contentOf(_ page: any Page, _ id: Int) -> ContentOverlay? {
        guard let held = windows[id], held.page === page, let content = held.surface else { return nil }
        let surfaceId = held.overlayId ?? next()
        held.overlayId = surfaceId
        return ContentOverlay(content: content, id: surfaceId) { [weak self, weak held] in
            if let overlay = held?.overlay, !overlay.isClosed { return overlay }
            let overlay: any OverlaySurface = self?.surface(page, surfaceId)
                ?? SurfaceView(id: surfaceId, carrier: nil) { _, _ in }
            held?.overlay = overlay
            return overlay
        }
    }

    // Where the keyboard of a mod's page goes: the content of its window that is key, or of the first it opened, or
    // the page itself while it has none.
    func keyboardOf(_ page: any Page) -> AnyObject {
        let own = windows.values.filter { $0.page === page && $0.surface != nil }.sorted { $0.id < $1.id }
        let key = own.first { desktop.isKey($0.id) } ?? own.first

        return key?.surface ?? page
    }

    // The paths dropped last on the surface of `page`'s window `name`, or where `name` is nil, on any surface of its
    // windows; nil for a page with no window of such a surface.
    func droppedFiles(of page: any Page, surface name: String?) -> [String]? {
        let own = windows.values.filter { $0.page === page && (name == nil || $0.name == name) }
        let surfaces = own.compactMap { $0.surface as? SurfaceView }
        guard let last = surfaces.max(by: { $0.dropOrder < $1.dropOrder }) else { return nil }
        return last.droppedFiles
    }

    // MARK: - Private
    // A normal window, `width` by `height`, or `size`, no smaller than its minimum, under the title bar its options
    // give it, key unless `activates` is false; a panel window with no anchor, as big, in the bar, or a view at the
    // place it names, a place the shell does not name refused; or an overlay window, as big, floating over every
    // app's, given the keyboard unless `activates` is false. One open of its name already is brought forward, a view
    // shown by activation. Answers `{ id, surface }`.
    private func open(_ page: any Page, _ options: JSONValue) throws -> JSONValue {
        took(page)
        let name = options["name"]?.string ?? ""
        let activates = options["activates"] != .bool(false)
        if let same = windows.values.first(where: { $0.page === page && $0.name == name }) {
            desktop.orderFront(same.id, activates: activates)
            if activates { desktop.show(same.id) }
            return Self.answer(same.id)
        }
        let level = options["level"]?.string ?? "normal"
        let told = { (field: String) in level == "panel" ? options[field].flatMap { $0 == .null ? nil : $0 } : nil }
        let anchor = told("anchor").flatMap(Anchor.Name.of)
        if told("anchor") != nil, anchor == nil {
            throw CallError(
                "[deckit] takes an anchor { mod, id }, each a text",
                kind: "INVALID_ARGUMENT",
                stage: "call"
            )
        }
        let place = told("place")?.string.flatMap(Anchored.Place.init(rawValue:))
        if told("place") != nil, place == nil || anchor != nil {
            throw CallError(
                "[deckit] takes a place the shell names, or an anchor",
                kind: "INVALID_ARGUMENT",
                stage: "call"
            )
        }
        guard ["normal", "overlay", "panel"].contains(level), let mod = modOf(page) else {
            throw CallError("[deckit] a window of the level \(level) opens on no desktop")
        }
        if let anchor, desktop.refusesAnchor(mod, anchor) {
            throw CallError(
                "[deckit] \(mod) is not given the anchor \(anchor.id) of \(anchor.mod)",
                kind: "NOT_PERMITTED",
                stage: "call"
            )
        }
        let id = next()
        let held = Held(id: id, page: page, name: name)
        windows[id] = held
        closesWith(page)
        if page.laysContent {
            _ = allowSurface(page, Self.surfaceName(id)) { [weak self, weak held] surface in
                guard let self, let held, windows[id] === held else { return surface.close() }
                held.surface = surface
                desktop.setContent(id, surface)
            }
        }
        let number = { (field: String) in options[field]?.finite }
        let size = Size(width: number("width") ?? Self.size.width, height: number("height") ?? Self.size.height)
        switch level {
        case "panel":
            desktop.openPanel(
                id,
                mod: mod,
                name: name,
                page: page as? any StagePage,
                size: size,
                place: place,
                anchor: anchor,
                activates: activates
            )
        case "overlay":
            desktop.openFloating(
                id,
                mod: mod,
                name: name,
                page: page as? any StagePage,
                size: size,
                activates: activates
            )
        default:
            desktop.open(
                id,
                mod: mod,
                name: name,
                page: page as? any StagePage,
                size: size,
                minimum: Size(width: number("minWidth") ?? 0, height: number("minHeight") ?? 0),
                bar: Self.barOf(options),
                title: options["title"]?.string ?? "",
                activates: activates
            )
        }
        if !page.laysContent {
            let surface = surface(page, id)
            held.surface = surface
            desktop.setContent(id, surface)
        }

        return Self.answer(id)
    }

    // Closed, the page told unless it is what went, before the windows left hear what came of it, and its content
    // closed; a web page apart closed after its window.
    private func close(_ id: Int) {
        if let shown = aparts.removeValue(forKey: id) {
            shown.content.isClosed = true
            desktop.close(id)
            return shown.apart.close()
        }
        guard let held = windows.removeValue(forKey: id) else { return }
        if let page = held.page, !page.isGone {
            try? channels?.tell(page, on: Channels.ShellWindow.closed, .object(["id": .number(Double(id))]))
        }
        desktop.close(id)
        held.surface?.close()
        held.overlay?.close()
    }

    // The surface `id` the page's carrier shows, as content of a window of the page's: its size, the input put into
    // it and its reader's calls go to the page by `id`.
    private func surface(_ page: any Page, _ id: Int) -> SurfaceView {
        let carried = page as? any FramesPage
        let carrier: (any SurfaceCarrier)? = carried?.layers.map { $0 as any SurfaceCarrier } ?? carried?.frames
        let surface = SurfaceView(id: id, carrier: carrier) { [weak self, weak page] size, scale in
            guard let self, let page, !page.isGone else { return }
            let told: JSONValue = .object([
                "id": .number(Double(id)),
                "width": .number(Double(size.width)),
                "height": .number(Double(size.height)),
                "scale": .number(Double(scale))
            ])
            try? channels?.tell(page, on: Channels.ShellSurface.size, told)
        }
        surface.onInput = { [weak self, weak page, weak surface] event, seat in
            guard let channels = self?.channels, let page, !page.isGone else { return false }
            let told: JSONValue = .object(["id": .number(Double(id)), "seat": .string(seat), "event": event])
            let answer = try? await channels.ask(page, on: Channels.ShellSurface.input, told, timeout: 2)
            guard case let .object(members)? = answer else { return false }
            if case .bool(true)? = members["drags"] { surface?.drags() }
            return members["taken"] == .bool(true)
        }
        surface.onMove = { [weak self, weak surface] move in
            guard let self, let surface else { return }
            desktop.move(holding: surface.view, move)
        }
        surface.onRead = { [weak self, weak page] call in
            guard let channels = self?.channels, let page, !page.isGone else { return nil }
            let told: JSONValue = .object(["id": .number(Double(id)), "call": .string(call)])
            return try? await channels.ask(page, on: Channels.ShellSurface.read, told, timeout: 2)
        }
        surface.onUnhandled = { [weak self] event in self?.unhandled(event) }

        return surface
    }

    private func resize(_ id: Int, _ told: JSONValue) {
        guard let width = told["width"]?.finite, let height = told["height"]?.finite else { return }
        desktop.resize(id, Size(width: width, height: height))
    }

    // A drag the page reports of its content's drag regions, `dx`, `dy` from the press, told as it begins where it
    // pressed in the content (`x`, `y`).
    private func move(_ id: Int, _ told: JSONValue) {
        guard let phase = told["phase"]?.string.flatMap(Desktop.Phase.init(rawValue:)),
            let dx = told["dx"]?.finite,
            let dy = told["dy"]?.finite else { return }
        let pressed = told["x"]?.finite.flatMap { x in told["y"]?.finite.map { y in Point(x: x, y: y) } }
        desktop.move(id, phase, by: Point(x: dx, y: dy), pressed: pressed)
    }

    // A page's document that ends takes its windows with it.
    private func closesWith(_ page: any Page) {
        let key = ObjectIdentifier(page)
        guard !heard.contains(key) else { return }
        heard.insert(key)
        _ = channels?.whenEnds(page) { [weak self, weak page] _ in
            guard let self else { return }
            heard.remove(key)
            for held in windows.values where held.page == nil || held.page === page { close(held.id) }
        }
    }

    private func tell(_ id: Int, _ state: Desktop.State) {
        guard let page = windows[id]?.page else { return }
        let titleBar: JSONValue = state.titleBar.map { guide in
            .object(["height": .number(guide.height), "controlsWidth": .number(guide.controlsWidth)])
        } ?? .null
        try? channels?.tell(page, on: Channels.ShellWindow.state, .object([
            "id": .number(Double(id)),
            "shown": .bool(state.shown),
            "key": .bool(state.key),
            "width": .number(state.width),
            "height": .number(state.height),
            "titleBar": titleBar,
            "room": state.room.map { room in
                .object(["width": .number(room.width), "height": .number(room.height)])
            } ?? .null
        ]))
    }

    // The next id of a window or a surface, none given twice.
    private func next() -> Int {
        count += 1
        return count
    }

    private static func surfaceName(_ id: Int) -> String {
        "deckit-window-\(id)"
    }

    private static func answer(_ id: Int) -> JSONValue {
        .object(["id": .number(Double(id)), "surface": .string(surfaceName(id))])
    }

    // The title bar a window's options give it: its style, its height, where its buttons stand and which act.
    private static func barOf(_ options: JSONValue) -> Layout.Bar {
        Layout.Bar(
            style: options["titleBar"]?.string == "unified" ? .unified : .titled,
            height: options["titleBarHeight"]?.finite ?? Layout.titleBarHeight,
            origin: (options["controlsX"]?.finite, options["controlsY"]?.finite),
            enabled: [
                .close: options["closable"] != .bool(false),
                .minimize: options["minimizable"] != .bool(false),
                .zoom: options["resizable"] != .bool(false)
            ]
        )
    }
}
