//
//  Mods.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit
import DeckitWire

// The mods as a mod with deckit.mods manages them: what it reads of every mod, installing and removing them, launching
// them, launching them again and quitting them, pinning the owner of each interface, and what one has stored where
// the core keeps it, in its pages' storage and in each layer stacked that keeps something of it. A launch and a
// relaunch it asks for are told to `requests` as its requests of that mod. The mods are as the core last read them;
// each time it reads them again here, the runs are reconciled with them.
@MainActor
public final class Mods {
    // MARK: - Property
    private let core: Core
    private let passage: Passage
    private let identity: Identity
    private let runner: Runner
    private let requests: Requests
    private let setup: Setup
    private let storage: any PageStorage
    private let log: Log
    // The pages told when what `list`, `runs` or `interfaces` answer may have changed.
    private var watching: [ObjectIdentifier: any Page] = [:]
    private var installedListeners: [Int: (String) -> Void] = [:]
    private var removedListeners: [Int: (String) -> Void] = [:]
    private var changeListeners: [Int: () -> Void] = [:]
    private var sequence = 0

    // The channels it declares as deckit's own.
    private static let channels = [
        Channels.DeckitMods.list,
        Channels.DeckitMods.runs,
        Channels.DeckitMods.interfaces,
        Channels.DeckitMods.install,
        Channels.DeckitMods.remove,
        Channels.DeckitMods.launch,
        Channels.DeckitMods.relaunch,
        Channels.DeckitMods.quit,
        Channels.DeckitMods.pin,
        Channels.DeckitMods.usage,
        Channels.DeckitMods.watchMods,
        Channels.DeckitMods.modsChanged
    ]

    // MARK: - Initializer
    public init(
        core: Core,
        passage: Passage,
        identity: Identity,
        runner: Runner,
        requests: Requests,
        setup: Setup,
        storage: any PageStorage,
        log: Log
    ) {
        self.core = core
        self.passage = passage
        self.identity = identity
        self.runner = runner
        self.requests = requests
        self.setup = setup
        self.storage = storage
        self.log = log
        passage.declare(Self.channels)
        listen()
    }

    // MARK: - Public
    // What mods removed with their data left to erase is erased.
    public func start() async {
        let uncleared: [String]
        do {
            uncleared = try await core.uncleared()
        } catch {
            return log.warn("could not read which mods removed are left to erase: \(error)")
        }
        for id in uncleared {
            do {
                try await erase(id)
            } catch {
                log.warn("could not erase what is kept of \(id): \(error)")
            }
        }
    }

    // `listener(id)` is told of a mod installed, once the one it replaced, if that ran, has launched again. Answers its
    // off.
    @discardableResult
    public func onInstalled(_ listener: @escaping (String) -> Void) -> () -> Void {
        sequence += 1
        let id = sequence
        installedListeners[id] = listener

        return { [weak self] in self?.installedListeners[id] = nil }
    }

    // `listener(id)` is told of a mod removed, before what runs in its place launches, while its run, if any, has not
    // ended. Answers its off.
    @discardableResult
    public func onRemoved(_ listener: @escaping (String) -> Void) -> () -> Void {
        sequence += 1
        let id = sequence
        removedListeners[id] = listener

        return { [weak self] in self?.removedListeners[id] = nil }
    }

    // `listener` is told as what `list`, `runs` or `interfaces` answer may have changed. Answers its off.
    @discardableResult
    public func onChange(_ listener: @escaping () -> Void) -> () -> Void {
        sequence += 1
        let id = sequence
        changeListeners[id] = listener

        return { [weak self] in self?.changeListeners[id] = nil }
    }

    // MARK: - Private
    private func listen() {
        passage.answer(Channels.DeckitMods.list) { [weak self] _, _ in
            try await self?.list() ?? .null
        }
        passage.answer(Channels.DeckitMods.runs) { [weak self] _, _ in
            try await self?.runs() ?? .null
        }
        passage.answer(Channels.DeckitMods.interfaces) { [weak self] _, _ in
            try await self?.interfaces() ?? .null
        }
        passage.answer(Channels.DeckitMods.install) { [weak self] payload, _ in
            try await self?.install(payload["folder"]?.text ?? "", dryRun: payload["dryRun"] == .bool(true)) ?? .null
        }
        passage.answer(Channels.DeckitMods.remove) { [weak self] payload, _ in
            try await self?.remove(payload["id"]?.text ?? "", erasing: payload["erase"] == .bool(true)) ?? .null
        }
        passage.answer(Channels.DeckitMods.launch) { [weak self] payload, page in
            guard let self else { return .null }
            let by = try identity.mod(from: page).id
            let id = payload["id"]?.text ?? ""
            requests.tell(from: by, to: id)
            try await runner.launch(id, by: by)
            return .null
        }
        passage.answer(Channels.DeckitMods.relaunch) { [weak self] payload, page in
            guard let self else { return .null }
            let by = try identity.mod(from: page).id
            let id = payload["id"]?.text ?? ""
            requests.tell(from: by, to: id)
            try await runner.relaunch([id], by: by)
            return .null
        }
        passage.answer(Channels.DeckitMods.quit) { [weak self] payload, page in
            guard let self else { return .null }
            try await runner.quit(payload["id"]?.text ?? "", by: try identity.mod(from: page).id)
            return .null
        }
        passage.answer(Channels.DeckitMods.pin) { [weak self] payload, _ in
            guard let self else { return .null }
            try await core.pin(payload["interface"]?.text ?? "", to: payload["mod"]?.text)
            try await reread()
            return .null
        }
        passage.answer(Channels.DeckitMods.usage) { [weak self] payload, _ in
            try await self?.usage(payload["id"]?.text ?? "") ?? .null
        }
        passage.hear(Channels.DeckitMods.watchMods) { [weak self] _, page in
            let key = ObjectIdentifier(page)
            guard let self, watching[key] == nil else { return }
            watching[key] = page
            identity.whenEnds(page) { [weak self] _ in self?.watching[key] = nil }
        }
        runner.observe { [weak self] _, _ in self?.tellChanged() }
        runner.onProblem { [weak self] _ in self?.tellChanged() }
    }

    private func tellChanged() {
        for page in watching.values { passage.tell(page, on: Channels.DeckitMods.modsChanged) }
        for (_, listener) in changeListeners.sorted(by: { one, other in one.key < other.key }) { listener() }
    }

    // Every mod the core last read, in the mods' order, each `{ id, mod, refusal, folder, installed, shipped, system,
    // hides }`: `mod` its manifest, absent for one refused; `refusal`, `{ stage, kind, message }` at `read`, absent
    // for one taken, `kind` null for a problem that is no refusal.
    private func list() async throws -> JSONValue {
        .array(try await core.lastRead().map { mod in
            let read = try JSONValue(encoding: mod).members ?? [:]
            var entry: [JSONName: JSONValue] = [
                "id": .string(mod.manifest.id),
                "folder": read["folder"] ?? .null,
                "installed": .bool(mod.installed),
                "shipped": .bool(mod.shipped),
                "system": .bool(mod.system),
                "hides": read["hides"] ?? .array([])
            ]
            if let problem = read["problem"]?.members {
                entry["refusal"] = .object([
                    "stage": .string("read"),
                    "kind": problem["kind"] ?? .null,
                    "message": problem["message"] ?? .null
                ])
            } else {
                entry["mod"] = read["manifest"]
            }
            return .object(entry)
        })
    }

    // The latest run of each mod that loads, in the mods' order, each `{ id, state, refusal, problem, failed,
    // launchedAt, summary }`: `refusal` what it is refused with at launch, absent while it is none; `launchedAt` in ms
    // since the epoch; `summary` what the run's layers report it contributes, null before it runs and once it has
    // ended, and while it launches or terminates that of its latest run that launched, if any. A mod with no run since
    // the start is `notRunning`, with nothing else.
    private func runs() async throws -> JSONValue {
        .array(try await core.lastRead().filter { mod in mod.problem == nil }.map { mod in
            let id = mod.manifest.id
            guard let run = runner.runOf(id) else {
                return .object([
                    "id": .string(id),
                    "state": .string(RunState.notRunning.rawValue),
                    "problem": .null,
                    "failed": .bool(false),
                    "launchedAt": .null,
                    "summary": .null
                ])
            }
            var entry: [JSONName: JSONValue] = [
                "id": .string(id),
                "state": .string(run.state.rawValue),
                "problem": run.problem.map(JSONValue.string) ?? .null,
                "failed": .bool(run.failed),
                "launchedAt": run.launchedAt.map { date in .number((date.timeIntervalSince1970 * 1000).rounded()) }
                    ?? .null,
                "summary": summary(of: run) ?? .null
            ]
            if let refusal = run.refusal { entry["refusal"] = refusal.value }
            return .object(entry)
        })
    }

    private func summary(of run: ModRun) -> JSONValue? {
        switch run.state {
        case .running:
            run.summary

        case .launching, .terminating:
            runner.launchedOf(run.mod)?.summary

        case .notRunning:
            nil
        }
    }

    // Each interface a mod provides or uses, `{ interface, name, owner, pinned, providers, clients }`, as the core last
    // read the mods, `clients` each mod that uses it, `{ id, major, problem }`, in the mods' order: `problem` why it
    // reaches no one by it, or null.
    private func interfaces() async throws -> JSONValue {
        let found = try await core.lastRead()
        return .array(try await core.interfaces().map { queue in
            var entry = try JSONValue(encoding: queue).members ?? [:]
            entry["clients"] = .array(found.flatMap { mod in
                mod.uses.filter { use in use.interface == queue.interface }.map { use in
                    .object([
                        "id": .string(mod.manifest.id),
                        "major": .number(Double(use.major)),
                        "problem": use.problem.map(JSONValue.string) ?? .null
                    ])
                }
            })
            return .object(entry)
        })
    }

    // The mod in `folder` installed, from any folder: a mod already runs code of its own, so restricting where it
    // comes from guards nothing. What a removal of the same id left to erase is erased first, so erasing it never
    // reaches this one. Answers the manifest of what it installs with `replaces`, whether it takes the place of an
    // installed mod, and with `dryRun` changes nothing.
    private func install(_ folder: String, dryRun: Bool) async throws -> JSONValue {
        if dryRun { return try answer(try await core.install(from: folder, dryRun: true)) }
        let id = try await core.install(from: folder, dryRun: true).manifest.id
        if try await core.uncleared().contains(id) { try await erase(id) }
        let installation = try await core.install(from: folder, dryRun: false)
        try await reread()
        for (_, listener) in installedListeners.sorted(by: { one, other in one.key < other.key }) {
            listener(installation.manifest.id)
        }

        return try answer(installation)
    }

    private func answer(_ installation: Installation) throws -> JSONValue {
        var members = try JSONValue(encoding: installation.manifest).members ?? [:]
        members["replaces"] = .bool(installation.replaces)
        return .object(members)
    }

    // What runs in its place is told before its run ends. Its run has ended, its page closed, before what it stored is
    // taken, so nothing writes it back. Answers whether what it stored was erased.
    private func remove(_ id: String, erasing: Bool) async throws -> JSONValue {
        let keeps = try await core.remove(id)
        for (_, listener) in removedListeners.sorted(by: { one, other in one.key < other.key }) { listener(id) }
        try await reread()
        guard erasing && keeps else { return .object(["erased": .bool(false)]) }
        try await erase(id)

        return .object(["erased": .bool(true)])
    }

    // The mods read again, whoever watches told, and the runs reconciled with those that load.
    private func reread() async throws {
        let mods = try await core.readCatalog()
        tellChanged()
        try await runner.reconcile(mods.filter { mod in mod.problem == nil })
    }

    // What the mod `id` has stored: the core's usage, the items its pages keep, and each place that keeps something.
    private func usage(_ id: String) async throws -> JSONValue {
        let usage = try await core.usage(id)
        var members = try JSONValue(encoding: usage).members ?? [:]
        members["values"] = .object(["count": .number(Double(try await storage.count(of: id)))])
        members["kept"] = .array(await kept(of: id, core: usage.kept).map(JSONValue.string))

        return .object(members)
    }

    // The name of each layer that keeps something of the mod `id`, in the order they were stacked: one the core keeps
    // something for, among `core`, or one that keeps something outside the core. A name in `core` of no layer stacked
    // goes last.
    private func kept(of id: String, core: [String]) async -> [String] {
        var kept: [String] = []
        for layer in setup.stacked() {
            if core.contains(layer.name) {
                kept.append(layer.name)
            } else if let keeps = layer.keeps, await keeps.kept(id) {
                kept.append(layer.name)
            }
        }

        return kept + core.filter { name in !kept.contains(name) }
    }

    // What a mod removed with its data kept outside its own folder: the core erases its data folder, its records and
    // what is kept for it in the core, and notes it until its pages' storage and what each layer keeps of it outside
    // the core are cleared here. Each is cleared whether or not another fails; the note goes only once all are, so a
    // failure is tried again at the next start.
    private func erase(_ id: String) async throws {
        let core = core
        let storage = storage
        let steps: [@MainActor () async throws -> Void] = [
            { try await core.erase(id) },
            { try await storage.clear(of: id) }
        ] + setup.stacked().compactMap(\.keeps).map { keeps in { try await keeps.erase(id) } }
        var failure: (any Error)?
        for step in steps {
            do {
                try await step()
            } catch {
                failure = failure ?? error
            }
        }
        if let failure { throw failure }
        try await core.cleared(id)
    }
}
