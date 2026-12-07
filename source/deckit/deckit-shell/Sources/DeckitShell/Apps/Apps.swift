//
//  Apps.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitWeb
import DeckitWire

// The apps, what a mod with deckit.mods reads and does of them (deckit-sdk/shell/apps): every app in the catalog's
// order, marked open and asking for the local seat's attention; the apps open in the order the local seat had them in
// front; an app opened as the person opens it, as a request of the mod that asks; and an app quit. The icon of any mod
// is open to every mod. A page that watches is told each change of what `list` or `recent` answers.
@MainActor
final class Apps {
    // MARK: - Property
    // A mod that loads as the catalog last read it, with the fields it reads of it and its icon.
    private struct Read {
        let id: String
        let name: String
        let fields: [JSONName: JSONValue]
        let icon: String
    }

    // The host app's window comes in front of the machine's other apps, and the desktop comes up.
    var onFront: () -> Void = {}
    // The mods were read again, their icons among them.
    var onRead: () -> Void = {}

    private let desktop: Desktop
    private var deckit: (any ModsCatalog)?
    private var channels: LayerChannels?
    private var mods: [Read] = []
    private var reading: Task<Void, Never>? // the read under way, or the last one
    private var pages: [ObjectIdentifier: any Page] = [:] // the pages told each change
    private var told: JSONValue = .null // what `list` and `recent` answered as the pages were last told

    // MARK: - Initializer
    init(desktop: Desktop) {
        self.desktop = desktop
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        try channels.answer(Channels.ShellApps.list) { [weak self] _, _ in
            guard let self else { throw CallError("the shell has ended") }
            await reading?.value
            return listed()
        }
        try channels.answer(Channels.ShellApps.icon) { [weak self] payload, _ in
            guard let self else { throw CallError("the shell has ended") }
            await reading?.value
            return .string(mods.first { mod in mod.id == payload["id"]?.string }?.icon ?? "")
        }
        try channels.answer(Channels.ShellApps.recent) { [weak self] _, _ in
            guard let self else { throw CallError("the shell has ended") }
            await reading?.value
            return recent()
        }
        try channels.answer(Channels.ShellApps.open) { [weak self] payload, page in
            guard let self else { throw CallError("the shell has ended") }
            let id = try await app(payload)
            if let from = (page as? ModPage)?.mod { desktop.request(from: from, to: id) }
            try await open(id)
            return .null
        }
        try channels.answer(Channels.ShellApps.quit) { [weak self] payload, _ in
            guard let self else { throw CallError("the shell has ended") }
            try await deckit?.quit(app(payload))
            return .null
        }
        try channels.answer(Channels.ShellApps.watch) { [weak self] _, page in
            guard let self else { throw CallError("the shell has ended") }
            await reading?.value
            if pages.isEmpty { told = seen() }
            let key = ObjectIdentifier(page)
            if pages[key] == nil {
                pages[key] = page
                channels.whenEnds(page) { [weak self] _ in self?.pages[key] = nil }
            }
            return .null
        }
        desktop.onChange { [weak self] in self?.changed() }
    }

    // The mods read once deckit started, and again on each change of them.
    func serve(_ deckit: any ModsCatalog) {
        self.deckit = deckit
        reading = Task { [weak self] in
            _ = try? await deckit.onChange { Task { @MainActor [weak self] in self?.read() } }
        }
        read()
    }

    // The icon of each mod, once the read under way is done.
    func icons() async -> [String: String] {
        await reading?.value
        return Dictionary(mods.map { mod in (mod.id, mod.icon) }) { first, _ in first }
    }

    // MARK: - Private
    // The app `id`, the local seat's: the host app's window comes up where it may activate; then one that does not run
    // launches, and one launching is waited for; then its windows come in front, or, with none open while it runs, its
    // instance's open() is called. Throws the launch's refusal.
    private func open(_ id: String) async throws {
        guard let deckit else { return }
        if desktop.mayActivate(id) { onFront() }
        let run = try await deckit.runs().first { one in one.run.mod == id }?.run
        switch run?.state {
        case .running, .terminating: break
        case .notRunning where run?.relaunches == true: break
        default: try await deckit.launch(id)
        }
        guard !desktop.forward(id),
            let ran = try await deckit.runs().first(where: { one in one.run.mod == id }), ran.run.state == .running,
            let page = ran.page
        else { return }
        try channels?.tell(page, on: Channels.ShellWindow.appOpen)
    }

    // The id `payload` names, refused at call, INVALID_ARGUMENT, where it names no app.
    private func app(_ payload: [JSONName: JSONValue]) async throws -> String {
        await reading?.value
        let id = payload["id"]?.string ?? ""
        guard mods.contains(where: { mod in mod.id == id && AppFields.isApp(mod.fields) }) else {
            throw CallError("\(id) is no app", kind: "INVALID_ARGUMENT", stage: "call")
        }

        return id
    }

    private func read() {
        let before = reading
        reading = Task { [weak self] in
            await before?.value
            guard let deckit = self?.deckit, let listed = try? await deckit.list() else { return }
            var next: [Read] = []
            for mod in listed where mod.problem == nil {
                let id = mod.manifest.id
                let fields = mod.manifest.fields
                var text: String?
                if let path = AppFields.iconPath(fields) { text = try? await deckit.readFile(path, in: id) }
                next.append(Read(id: id, name: mod.manifest.name, fields: fields, icon: AppFields.icon(text)))
            }
            self?.mods = next
            self?.changed()
            self?.onRead()
        }
    }

    // Each page that watches is told once what `list` or `recent` answers reads otherwise.
    private func changed() {
        guard let channels, !pages.isEmpty else { return }
        let now = seen()
        guard now != told else { return }
        told = now
        for page in pages.values {
            Task { _ = try? await channels.ask(page, on: Channels.ShellApps.changed) }
        }
    }

    // What `list` and `recent` answer now, as one.
    private func seen() -> JSONValue {
        .array([listed(), recent()])
    }

    // The ids of the apps open, the one last in front of the local seat first, each after in the order it was last in
    // front, then those never in front, in the order they became open.
    private func recent() -> JSONValue {
        let apps = Set(mods.filter { mod in AppFields.isApp(mod.fields) }.map(\.id))
        let opened = desktop.modsOpen.filter(apps.contains)
        let fronts = desktop.fronts.filter(opened.contains)
        return .array((fronts + opened.filter { id in !fronts.contains(id) }).map(JSONValue.string))
    }

    // Every app, in the catalog's order, marked open, with a normal window open, and asking for the local seat's
    // attention.
    private func listed() -> JSONValue {
        let (opened, attention) = (desktop.modsOpen, desktop.attention())
        return .array(mods.filter { mod in AppFields.isApp(mod.fields) }.map { mod in
            .object([
                "id": .string(mod.id),
                "name": .string(mod.name),
                "icon": .string(mod.icon),
                "keywords": .array(AppFields.keywords(mod.fields).map(JSONValue.string)),
                "open": .bool(opened.contains(mod.id)),
                "attention": .bool(attention.contains(mod.id))
            ])
        })
    }
}
