//
//  Region.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitWire

// The regions mods' pages give in their windows and the children's views shown in them (deckit-sdk/shell/region): a
// page gives a region for an interface its mod provides, its window and rect, places a child in it and ends it; a
// region ends with its page too. A parent's page is answered its children and told each change of them from there; a
// child that does not run launches as it is placed. A child's view is laid as it runs and registered a view, and its
// page is told as it comes on screen and as it leaves.
@MainActor
final class Region {
    // MARK: - Property
    // What the children's views are laid out in changed.
    var onChange: () -> Void = {}
    // Each run's page is taken as the runs are read.
    var took: (any Page) -> Void = { _ in }

    private let icons: () async -> [String: String]
    private let modOf: (any Page) -> String?
    private var deckit: (any ModsCatalog)?
    private var channels: LayerChannels?
    private var regions = RegionTable<ObjectIdentifier>()
    private var shown = Shown<ObjectIdentifier>()
    private var runs: [String: (run: ModRun, page: (any Page)?)] = [:] // each mod's latest run
    private var iconOf: [String: String] = [:]
    private var given: Set<ObjectIdentifier> = [] // the pages whose end ends their regions
    private var sent: [String: JSONValue] = [:] // parent mod -> its children as its page was last told them
    private var reading: Task<Void, Never>? // the read under way, or the last one

    // MARK: - Initializer
    // `icons()`: the icon of each mod; `modOf(page)`: the mod whose page it is, or nil.
    init(icons: @escaping () async -> [String: String], modOf: @escaping (any Page) -> String?) {
        self.icons = icons
        self.modOf = modOf
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        try channels.answer(Channels.ShellRegion.children) { [weak self] _, page in
            guard let self else { throw CallError("the shell has ended") }
            await reading?.value
            let parent = modOf(page)
            let children = childrenOf(parent)
            if let parent { sent[parent] = children }
            return children
        }
        try channels.hear(Channels.ShellRegion.rect) { [weak self] payload, page in
            guard let self, let parent = modOf(page), let named = payload["interface"]?.string,
                regions.providesOf(parent).contains(named), let region = payload["region"]?.finite
            else { return }
            let number = Int(region)
            let window = payload["window"]?.finite.map(Int.init)
            let (x, y) = (payload["x"]?.finite ?? 0, payload["y"]?.finite ?? 0)
            let rect = Rect(x: x, y: y, width: payload["width"]?.finite ?? 0, height: payload["height"]?.finite ?? 0)
            given(page)
            let key = ObjectIdentifier(page)
            if regions.setRect(key, number, parent: parent, interface: named, window: window, rect: rect) { onChange() }
        }
        try channels.answer(Channels.ShellRegion.place) { [weak self] payload, page in
            guard let self else { throw CallError("the shell has ended") }
            await reading?.value
            let number = Int(payload["region"]?.finite ?? 0)
            let (named, id) = (payload["interface"]?.string ?? "", payload["id"]?.string)
            do {
                let parent = modOf(page) ?? ""
                try regions.place(ObjectIdentifier(page), number, parent: parent, interface: named, child: id)
            } catch let refusal as RegionTable<ObjectIdentifier>.Refusal {
                throw CallError(refusal.message, kind: "INVALID_ARGUMENT", stage: "call")
            }
            given(page)
            if let id, !Self.launched(runs[id]?.run), let deckit { Task { try? await deckit.launch(id) } }
            onChange()
            return .null
        }
        try channels.hear(Channels.ShellRegion.end) { [weak self] payload, page in
            guard let self, let number = payload["region"]?.finite else { return }
            if regions.end(ObjectIdentifier(page), Int(number)) { onChange() }
        }
    }

    // The mods read once deckit started, and again on each change of them or their runs.
    func serve(_ deckit: any ModsCatalog) {
        self.deckit = deckit
        Task { [weak self] in
            _ = try? await deckit.onChange { Task { @MainActor [weak self] in self?.read() } }
        }
        read()
    }

    // The mods, their runs and their icons read again.
    func read() {
        let (before, icons) = (reading, icons)
        reading = Task { [weak self] in
            await before?.value
            guard let deckit = self?.deckit, let listed = try? await deckit.list(), let runs = try? await deckit.runs()
            else { return }
            let iconOf = await icons()
            guard let self else { return }
            regions.kin = Self.kin(listed)
            self.runs = Dictionary(runs.map { one in (one.run.mod, one) }) { _, last in last }
            runs.compactMap(\.page).forEach(took)
            self.iconOf = iconOf
            changed()
        }
    }

    // The children's views `parent`'s regions lay, each with the id of the window it is laid in and its rect in that
    // window's content.
    func laid(_ parent: String) -> [(child: String, page: any StagePage, window: Int, rect: Rect)] {
        regions.laidOut(parent, shows: shows).compactMap { one in
            guard let page = runs[one.child]?.page as? any StagePage else { return nil }
            return (one.child, page, one.window, one.rect)
        }
    }

    // The children's pages laid on screen are `laid`: each page is told as it comes and as it leaves.
    func show(_ laid: Set<ObjectIdentifier>) {
        let change = shown.show(laid)
        guard let channels, !change.opened.isEmpty || !change.closed.isEmpty else { return }
        let pages = runs.values.compactMap(\.page)
        for (keys, open) in [(change.closed, false), (change.opened, true)] {
            for page in pages where keys.contains(ObjectIdentifier(page)) {
                try? channels.tell(page, on: Channels.ShellRegion.visible, .object(["open": .bool(open)]))
            }
        }
    }

    // The mods that load as the regions read them, in their order.
    static func kin(_ listed: [Mod]) -> [RegionTable<ObjectIdentifier>.Kin] {
        listed.filter { mod in mod.problem == nil }.map(kin)
    }

    // Whether the run is under way, or its mod is loaded again once it ended.
    static func launched(_ run: ModRun?) -> Bool {
        guard let run else { return false }
        return run.state != .notRunning || run.relaunches
    }

    // MARK: - Private
    // The mod as the regions read it: the interface its view names as its parent, where it uses it, and the owner of
    // that interface where it reaches it.
    private static func kin(_ mod: Mod) -> RegionTable<ObjectIdentifier>.Kin {
        let id = mod.manifest.id
        var named: String?
        if case let .object(view)? = mod.manifest.fields["view"], case let .string(parent)? = view["parent"],
            mod.manifest.uses[parent] != nil {
            named = parent
        }
        let use = mod.uses.first { use in use.interface == named && use.problem == nil }
        let owner = use?.owner.flatMap { owner in owner == id ? nil : owner }
        let provides = Set(mod.manifest.provides.keys)
        return RegionTable.Kin(id: id, name: mod.manifest.name, provides: provides, interface: named, parent: owner)
    }

    // Interface -> its children `{ id, name, icon }`, for each interface `parent` provides.
    private func childrenOf(_ parent: String?) -> JSONValue {
        .object(Dictionary(uniqueKeysWithValues: regions.childrenOf(parent).map { named, kin in
            (JSONName(named), .array(kin.map { one in
                .object(["id": .string(one.id), "name": .string(one.name), "icon": .string(iconOf[one.id] ?? "")])
            }))
        }))
    }

    // Each parent's page is told its children as they change.
    private func changed() {
        for parent in Set(sent.keys).union(regions.kin.compactMap(\.parent)) {
            let children = childrenOf(parent)
            guard (sent[parent] ?? .object([:])) != children else { continue }
            sent[parent] = children
            guard let page = runs[parent]?.page else { continue }
            try? channels?.tell(page, on: Channels.ShellRegion.childrenChanged, .object(["children": children]))
        }
        onChange()
    }

    // The page's regions end with it.
    private func given(_ page: any Page) {
        let key = ObjectIdentifier(page)
        guard let channels, given.insert(key).inserted else { return }
        _ = channels.whenEnds(page) { [weak self] _ in
            guard let self else { return }
            given.remove(key)
            if regions.endAll(key) { onChange() }
        }
    }

    // A child's view is shown as it runs and registered a view.
    private func shows(_ id: String) -> Bool {
        guard let run = runs[id]?.run, run.state == .running, case let .object(summary)? = run.summary else {
            return false
        }
        return summary["view"] == .bool(true)
    }
}
