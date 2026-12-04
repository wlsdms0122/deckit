//
//  Windows.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire
import DeckitSystem

// The windows mods open, each a run's, on the desktop: a window's content is a document its mod's page opens beside
// itself by the name the open answers (`allowSurface`), and it closes with the page's document. One window of a name
// per run: opening the one open orders it front. Each page is told of its windows as they change, and of each it had
// that closed, unless the page is what went.
@MainActor
public final class Windows {
    // MARK: - Property
    // The size a window opens at where its mod gives none.
    static let size = Size(width: 720, height: 480)

    private final class Held {
        let id: Int
        weak var page: (any Page)?
        let name: String
        var surface: (any OverlaySurface)?

        init(id: Int, page: any Page, name: String) {
            self.id = id
            self.page = page
            self.name = name
        }
    }

    private let desktop: Desktop
    private let allowSurface: Overlay.AllowSurface
    private let modOf: (any Page) -> String?
    private var channels: LayerChannels?
    private var windows: [Int: Held] = [:]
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
            (Channels.ShellWindow.resize, { [weak self] id, told in self?.resize(id, told) }),
            (Channels.ShellWindow.setTitle, { [weak self] id, told in
                self?.desktop.setTitle(id, told["title"]?.string ?? "")
            })
        ]
        for (channel, handler) in heard {
            try channels.hear(channel) { [weak self] payload, page in
                guard let id = payload["id"]?.finite.map(Int.init), self?.windows[id]?.page === page else { return }
                handler(id, .object(payload))
            }
        }
    }

    // MARK: - Private
    // A normal window, `width` by `height`, or `size`, no smaller than its minimum, under the title bar its options
    // give it, key unless `activates` is false; a panel window with no anchor, as big, in the bar, or a view at the
    // place it names; or an overlay window, as big, floating over every app's, given the keyboard unless `activates`
    // is false. Answers `{ id, surface }`.
    private func open(_ page: any Page, _ options: JSONValue) throws -> JSONValue {
        let name = options["name"]?.string ?? ""
        let activates = options["activates"] != .bool(false)
        if let same = windows.values.first(where: { $0.page === page && $0.name == name }) {
            desktop.orderFront(same.id, activates: activates)
            return Self.answer(same.id)
        }
        let level = options["level"]?.string ?? "normal"
        let place = options["place"]?.string.flatMap(Anchored.Place.init(rawValue:))
        let panel = level == "panel" && options["anchor"] == nil && (options["place"] == nil || place != nil)
        guard ["normal", "overlay"].contains(level) || panel, let mod = modOf(page) else {
            throw CallError("[deckit] a window of the level \(level) opens on no desktop")
        }
        count += 1
        let id = count
        let held = Held(id: id, page: page, name: name)
        windows[id] = held
        closesWith(page)
        _ = allowSurface(page, Self.surfaceName(id)) { [weak self, weak held] surface in
            guard let self, let held, windows[id] === held else { return surface.close() }
            held.surface = surface
            desktop.setContent(id, surface)
        }
        let number = { (field: String) in options[field]?.finite }
        let size = Size(width: number("width") ?? Self.size.width, height: number("height") ?? Self.size.height)
        if panel {
            desktop.openPanel(id, mod: mod, name: name, size: size, place: place)
            return Self.answer(id)
        }
        if level == "overlay" {
            desktop.openFloating(id, mod: mod, name: name, size: size, activates: activates)
            return Self.answer(id)
        }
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

        return Self.answer(id)
    }

    // Closed, the page told unless it is what went, before the windows left hear what came of it, and its content
    // closed.
    private func close(_ id: Int) {
        guard let held = windows.removeValue(forKey: id) else { return }
        if let page = held.page, !page.isGone {
            try? channels?.tell(page, on: Channels.ShellWindow.closed, .object(["id": .number(Double(id))]))
        }
        desktop.close(id)
        held.surface?.close()
    }

    private func resize(_ id: Int, _ told: JSONValue) {
        guard let width = told["width"]?.finite, let height = told["height"]?.finite else { return }
        desktop.resize(id, Size(width: width, height: height))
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
