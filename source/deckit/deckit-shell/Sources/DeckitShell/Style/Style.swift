//
//  Style.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import Deckit
import DeckitWire
import DeckitSystem

// The styles each page the shell draws in wears, in order, the last winning: each document asks for them as it starts
// (`current`), and is told each new list in place (`changed`) until it ends. A mod with `deckit.styles` styles pages,
// each style for "*", every page, or a mod's id, that mod's page: what its manifest field `styles` names, a file of its
// bundle for each, from the time it is taken, running or not, and what its run registers while it runs. A page wears
// the mods' styles in the catalog's order, of one mod its declared styles before its run's, of each "*" before its
// own mod's id.
@MainActor
final class Style {
    // MARK: - Property
    static let field = "styles"
    static let permission = "deckit.styles"
    static let everyPage = "*"

    // `onChange()` hears each new read of the styles.
    var onChange: () -> Void = {}

    private struct Given {
        let id: String
        let declared: [String: String]
        let registered: [String: String]
    }

    private let modOf: (any Page) -> String? // the mod of a page, or nil for one the shell made
    private var pages: [ObjectIdentifier: (page: any Page, mod: String?, worn: [String])] = [:]
    private var given: [Given] = []
    private var deckit: (any ModsCatalog)?
    private var channels: LayerChannels?
    private var reading: Task<Void, Never>?

    // MARK: - Initializer
    init(modOf: @escaping (any Page) -> String?) {
        self.modOf = modOf
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        try channels.answer(Channels.ShellStyle.current) { [weak self] _, page in
            guard let self else { throw CallError("the shell has ended") }
            let key = ObjectIdentifier(page)
            if pages[key] == nil { channels.whenEnds(page) { [weak self] _ in self?.pages[key] = nil } }
            let mod = modOf(page)
            let worn = styles(of: mod)
            pages[key] = (page, mod, worn)
            return .array(worn.map(JSONValue.string))
        }
    }

    // The styles are read of the mods and their runs, and again at each change of them.
    func serve(_ deckit: any ModsCatalog) {
        self.deckit = deckit
        Task { [weak self] in
            _ = try? await deckit.onChange { Task { @MainActor [weak self] in self?.read() } }
        }
        read()
    }

    // Returns once the styles read so far are read.
    func settled() async {
        while let now = reading {
            await now.value
            guard now != reading else { return }
        }
    }

    // What the page of `mod`, or one the shell made for nil, wears.
    func styles(of mod: String?) -> [String] {
        given.flatMap { one in
            [one.declared, one.registered].flatMap { styles in
                [styles[Self.everyPage], mod.flatMap { mod in styles[mod] }].compactMap { css in css }
            }
        }
    }

    // MARK: - Private
    private func read() {
        let before = reading
        reading = Task { [weak self] in
            await before?.value
            guard let deckit = self?.deckit,
                let listed = try? await deckit.list(),
                let runs = try? await deckit.runs()
            else { return }
            var next: [Given] = []
            for mod in listed where mod.problem == nil && mod.granted.contains(Self.permission) {
                let id = mod.manifest.id
                var declared: [String: String] = [:]
                if case let .object(files) = mod.manifest.fields[JSONName(Self.field)] {
                    for (target, file) in files {
                        guard let path = file.string, let css = try? await deckit.readFile(path, in: id) else {
                            continue
                        }
                        declared[target.text] = css
                    }
                }
                let run = runs.first { one in one.run.mod == id }?.run
                var registered: [String: String] = [:]
                if run?.state == .running, case let .object(styles) = run?.contributions?[Self.field] {
                    for (target, css) in styles { registered[target.text] = css.string }
                }
                next.append(Given(id: id, declared: declared, registered: registered))
            }
            self?.given = next
            self?.tell()
            self?.onChange()
        }
    }

    // Each page is told its styles where they changed.
    private func tell() {
        for (key, one) in pages {
            let worn = styles(of: one.mod)
            guard worn != one.worn else { continue }
            pages[key]?.worn = worn
            try? channels?.tell(one.page, on: Channels.ShellStyle.changed, .object([
                "styles": .array(worn.map(JSONValue.string))
            ]))
        }
    }
}
