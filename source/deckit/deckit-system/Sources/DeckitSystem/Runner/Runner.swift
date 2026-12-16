//
//  Runner.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit
import DeckitWire

// The mods' runs, as the core decides when a mod runs: what is asked of the runs and what happens to a page is told
// the core, and the effects the core answers are done here in the order it answered them. A run's page says how it
// starts by its channels, each message carrying the run's number `load` answered.
@MainActor
public final class Runner {
    // MARK: - Property
    private let core: Core
    private let passage: Passage
    private let identity: Identity
    private let maker: any PageMaker
    let timeout: RunTimeout
    private let log: Log
    private var sandboxes: [String: Sandbox] = [:]
    // A transport connection's name -> the page that hosts a run on it, while the core verifies whose it is.
    private var offered: [String: any Page] = [:]
    // Principal -> the run a transport connection hosts for it.
    private var hosted: [String: Hosted] = [:]
    private var outsideListeners: [(ModRun) -> Void] = []
    private var observers: [(LifecycleNotification, ModRun) -> Void] = []
    private var problemListeners: [(ModRun) -> Void] = []
    // Mod id -> its latest run that launched, while the mod is in the catalog the runs were last reconciled with.
    private var launched: [String: ModRun] = [:]
    private var effectHandlers: [(EffectAnswer) -> Void] = []
    private var waiters: [Waiter] = []
    // Mod id -> how many reloads are bringing it back.
    private var reloading: [String: Int] = [:]
    // How many ends, as the app quits, are asking every run to end.
    private var ends = 0
    private var ending: Bool { ends > 0 }
    // Settled once the core has answered all that was asked of it, and its effects were done.
    private var asked: Task<Void, Never> = Task {}

    // The channels it declares as deckit's own.
    private static let channels = [
        Channels.DeckitRunner.load,
        Channels.DeckitRunner.described,
        Channels.DeckitRunner.started,
        Channels.DeckitRunner.problem,
        Channels.DeckitRunner.notStarted,
        Channels.DeckitRunner.quit,
        Channels.DeckitRunner.stop
    ]

    // MARK: - Initializer
    public init(
        core: Core,
        passage: Passage,
        identity: Identity,
        maker: any PageMaker,
        timeout: RunTimeout,
        log: Log
    ) {
        self.core = core
        self.passage = passage
        self.identity = identity
        self.maker = maker
        self.timeout = timeout
        self.log = log
        passage.declare(Self.channels)
        listen()
    }

    // MARK: - Public
    // The core launches the background mods. Returns once each has launched, or failed to.
    public func start() async throws {
        let effects = try await ask { core in try await core.start() }
        let launching = effects.compactMap { answer -> String? in
            guard case let .tell(.willLaunch, run) = answer.effect else { return nil }
            return run.principal
        }

        await until { [weak self] in
            guard let self else { return true }
            return launching.allSatisfy { id in runOf(id)?.state != .launching }
        }
    }

    // Each mod's latest run.
    public func runs() -> [ModRun] {
        sandboxes.values.compactMap(\.run)
    }

    // The latest run of a mod, or of a principal a transport connection hosts.
    public func runOf(_ mod: String) -> ModRun? {
        sandboxes[mod]?.run ?? hosted[mod]?.run
    }

    // The mod's latest run that launched, ended or not.
    public func launchedOf(_ mod: String) -> ModRun? {
        launched[mod]
    }

    // `observer(notification, run)` is told each of the lifecycle's notifications, for every mod's run.
    public func observe(_ observer: @escaping (LifecycleNotification, ModRun) -> Void) {
        observers.append(observer)
    }

    // `listener(run)` is told each problem kept against a mod's run.
    public func onProblem(_ listener: @escaping (ModRun) -> Void) {
        problemListeners.append(listener)
    }

    // `listener(run)` is told of a run a transport connection hosts each time the core tells of it.
    public func onOutside(_ listener: @escaping (ModRun) -> Void) {
        outsideListeners.append(listener)
    }

    // `handler(effect)` is handed each effect the core answers that is not the runner's to do, and does those that are
    // its own.
    public func handleEffects(with handler: @escaping (EffectAnswer) -> Void) {
        effectHandlers.append(handler)
    }

    // The mod launches as asked, `by` the mod that asks or the shell for none, and one whose run terminates once that
    // run has ended. One launching or running is left as it is. Returns once it has launched, or ended; throws what
    // the run it asked for is refused with at launch where it did not launch, and NOT_LAUNCHED while the app quits.
    public func launch(_ id: String, by asker: String? = nil) async throws {
        let quitting = CallError("\(id) does not launch while the app quits", kind: "NOT_LAUNCHED", stage: "launch")
        guard !ending else { throw quitting }
        let before = runOf(id)
        let effects = try await ask { core in try await core.launch(id, by: asker) }
        let launched = effects.contains { answer in
            guard case let .tell(.willLaunch, run) = answer.effect else { return false }
            return run.principal == id
        }
        var run = launched ? runOf(id) : nil
        if let before, before.state == .terminating {
            await until { before.state != .terminating }
            run = runOf(id) === before ? nil : runOf(id)
            if run == nil && ending { throw quitting }
        }
        let waited = run
        await until { [weak self] in (waited ?? self?.runOf(id))?.state != .launching }

        if let refusal = run?.refusal { throw refusal }
    }

    // The mods named terminate. Returns once the run each had has ended, whether or not it launches again.
    public func unload(_ ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        let ending = ids.map(runOf)
        _ = try await ask { core in try await core.unload(ids) }

        await until { ending.allSatisfy { run in (run?.state ?? .notRunning) == .notRunning } }
    }

    // The mod quits as asked, as `unload` ends it, `by` refused as `launch` refuses it. Returns once the run it had
    // has ended.
    public func quit(_ id: String, by asker: String? = nil) async throws {
        let ending = runOf(id)
        _ = try await ask { core in try await core.quit(id, by: asker) }

        await until { (ending?.state ?? .notRunning) == .notRunning }
    }

    // The mods named terminate, or are not running, and then each launches as `launch` does, `by` the mod that asks,
    // their runs saying meanwhile that they load again. Returns once each has launched again, or failed to.
    public func relaunch(_ ids: [String], by asker: String? = nil) async throws {
        mark(ids, relaunches: true)
        defer { mark(ids, relaunches: false) }
        try await unload(ids)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for id in ids { group.addTask { try await self.launch(id, by: asker) } }
            try await group.waitForAll()
        }
    }

    // Every mod with a sandbox terminates and loads again.
    public func relaunchAll() async throws {
        let ids = Array(sandboxes.keys)
        try await reload(ids, ids)
    }

    // Every run asked to end as the app quits, each in its own time: returns once each has ended. No mod launches or
    // loads while any end has not returned; a quit called off leaves the runs ended.
    public func end() async {
        ends += 1
        defer { ends -= 1 }
        do {
            try await unload(Array(sandboxes.keys) + Array(hosted.keys))
        } catch {
            log.error("the mods were not stopped as the app quit: \(error)")
        }
    }

    // The catalog read again, as `mods`: a mod that arrives loads only as something asks for it, and one that leaves
    // goes. One whose code changed goes, and loads again if it ran. The core is asked first what the owners come to: a
    // connection to a mod that no longer owns its interface ends, and one to the owner now stands. Returns once each
    // changed mod that ran has launched again, or failed to.
    public func reconcile(_ mods: [Mod]) async throws {
        let current = mods.reduce(into: [String: Mod]()) { current, mod in current[mod.manifest.id] = mod }
        let stale = sandboxes.filter { id, sandbox in current[id]?.revision != sandbox.mod.revision }.map(\.key)
        let changed = stale.filter { id in current[id] != nil && (runOf(id)?.state ?? .notRunning) != .notRunning }
        launched = launched.filter { id, _ in current[id] != nil }
        try await ask { core in try await core.reconnect() }
        try await reload(stale, changed)
    }

    // A transport connection that arrived offers to host a run while the core verifies whose it is: the core opens the
    // run on it by the name `transport`. Answers what withdraws the offer.
    func offer(transport: String, page: any Page) -> () -> Void {
        offered[transport] = page
        return { [weak self] in self?.offered[transport] = nil }
    }

    // The mod a sandbox is open for.
    func mod(of id: String) -> Mod? {
        sandboxes[id]?.mod
    }

    // What the core answers is done before anything asked after it is.
    @discardableResult
    func ask(
        _ call: @escaping @Sendable (Core) async throws -> [EffectAnswer]
    ) async throws -> [EffectAnswer] {
        try await ask(call) { effects in effects }
    }

    // The core's answer to `call`, once the effects it holds were done.
    func ask<Answer: Sendable>(
        _ call: @escaping @Sendable (Core) async throws -> Answer,
        effects: @escaping (Answer) -> [EffectAnswer]
    ) async throws -> Answer {
        let previous = asked
        let core = core
        let answered = Task { @MainActor [weak self] () -> Result<Answer, any Error> in
            await previous.value
            do {
                let answer = try await call(core)
                self?.apply(effects(answer))
                return .success(answer)
            } catch {
                return .failure(error)
            }
        }
        asked = Task { _ = await answered.value }

        return try await answered.value.get()
    }

    // What the core answers to `call` is done in turn, and a refusal logged as `what` not taken.
    func send(_ call: @escaping @Sendable (Core) async throws -> [EffectAnswer], _ what: String) {
        Task { [weak self] in
            do {
                try await self?.ask(call)
            } catch {
                self?.log.error("the core did not take \(what): \(error)")
            }
        }
    }

    // MARK: - Private
    // Each mod named loads, and one whose run terminates once that run has ended, as the core keeps it. One launching
    // or running is left as it is, one at the relaunch limit too, and none loads while the app quits. Returns once
    // each has launched, or failed to.
    private func load(_ ids: [String]) async throws {
        guard !ids.isEmpty, !ending else { return }
        let before = ids.map(runOf)
        try await ask { core in try await core.load(ids) }

        await until { [weak self] in
            before.allSatisfy { run in run?.state != .terminating }
                && ids.allSatisfy { id in self?.runOf(id)?.state != .launching }
        }
    }

    // The mods named in `unloading` unload, and then each mod in `ids` loads, the runs of those that have one saying
    // meanwhile that they load again.
    private func reload(_ unloading: [String], _ ids: [String]) async throws {
        mark(ids, relaunches: true)
        defer { mark(ids, relaunches: false) }
        try await unload(unloading)
        try await load(ids)
    }

    // A reload starting or ending for the mods: their latest runs say they load again while any reload is bringing
    // them back.
    private func mark(_ ids: [String], relaunches: Bool) {
        for id in Set(ids) {
            let count = reloading[id, default: 0] + (relaunches ? 1 : -1)
            reloading[id] = count > 0 ? count : nil
            sandboxes[id]?.run?.relaunches = count > 0
        }
    }

    // Every effect is done, then what waits on what the core told.
    private func apply(_ effects: [EffectAnswer]) {
        for answer in effects { act(answer) }
        let done = waiters.filter { waiter in waiter.done() }
        waiters.removeAll { waiter in waiter.done() }
        for waiter in done { waiter.resume.resume() }
    }

    private func act(_ answer: EffectAnswer) {
        switch answer.effect {
        case let .open(job):
            if case let .transport(name) = job.host, let page = offered.removeValue(forKey: name) {
                return host(job.principal, on: page, granted: job.permissions)
            }
            guard let mod = answer.found else { return handOver(answer) }
            open(mod, granted: job.permissions)

        case let .loadPage(principal):
            guard let sandbox = sandboxes[principal], !sandbox.loadedItself else { return }
            sandbox.page.load()

        case let .tell(notification, run):
            tell(notification, run, refusal: answer.refusal)

        case let .keep(told):
            guard let run = runOf(told.principal) else { return }
            run.update(told, refusal: answer.refusal)
            guard sandboxes[told.principal] != nil else { return }
            for listener in problemListeners { listener(run) }

        case let .stop(principal, number):
            stop(principal, number)

        case let .kill(principal):
            hosted[principal]?.page.close()
            guard let sandbox = sandboxes[principal] else { return }
            sandbox.page.close()
            sandbox.page = makePage(for: sandbox.mod, granted: sandbox.granted)
            sandbox.loadedItself = false

        case let .close(principal):
            sandboxes.removeValue(forKey: principal)?.page.close()
            hosted.removeValue(forKey: principal)?.page.close()

        case .connect, .disconnect, .deliver, .wait, .refuse:
            handOver(answer)
        }
    }

    private func handOver(_ answer: EffectAnswer) {
        for handler in effectHandlers { handler(answer) }
    }

    private func until(_ done: @escaping () -> Bool) async {
        guard !done() else { return }
        await withCheckedContinuation { continuation in
            waiters.append(Waiter(done: done, resume: continuation))
        }
    }

    // A run is one object from willLaunch on. What follows the mods' runs is told of a mod's run alone.
    private func tell(_ notification: LifecycleNotification, _ told: Run, refusal: (any Refusal)?) {
        if let hosted = hosted[told.principal] {
            if notification == .willLaunch {
                hosted.run = ModRun(mod: told.principal, number: told.number, relaunches: false)
                limitLaunch(told.principal, told.number)
            }
            guard let run = hosted.run else { return }
            run.update(told, refusal: refusal)
            for listener in outsideListeners { listener(run) }
            return
        }
        guard let sandbox = sandboxes[told.principal] else { return }
        if notification == .willLaunch {
            sandbox.run = ModRun(mod: told.principal, number: told.number, relaunches: reloading[told.principal] != nil)
            limitLaunch(told.principal, told.number)
        }
        guard let run = sandbox.run else { return }
        run.update(told, refusal: refusal)
        if notification == .didLaunch { launched[run.mod] = run }
        for observer in observers { observer(notification, run) }
    }

    private func open(_ mod: Mod, granted: [String]) {
        let page = makePage(for: mod, granted: granted)
        sandboxes[mod.manifest.id] = Sandbox(mod: mod, granted: granted, page: page)
    }

    // The run of a transport connection the core verified: the connection is the principal's from now on, with the
    // permissions its job holds, and a run it hosts crashes as it closes.
    private func host(_ principal: String, on page: any Page, granted: [String]) {
        let hosted = Hosted(page: page)
        self.hosted[principal] = hosted
        identity.add(page, mod: PageMod(id: principal, granted: granted))
        identity.watch(page) { [weak self, weak hosted] ending in
            guard ending == .destroyed else { return }
            self?.crash(hosted?.run, "its transport connection closed")
        }
    }

    // The sandbox's page, known as the mod's before it loads, so what it asks as it starts is the mod's. A page that
    // did not load, or whose process ended, crashes the run it hosts.
    private func makePage(for mod: Mod, granted: [String]) -> any Page {
        let page = maker.page(for: mod)
        let id = mod.manifest.id
        page.listener = passage
        identity.add(page, mod: PageMod(id: id, granted: granted))
        identity.watch(page) { [weak self] ending in
            guard let self, let sandbox = sandboxes[id] else { return }
            switch ending {
            case let .failed(why):
                sandbox.loadedItself = false
                crash(sandbox.run, "its page did not load (\(why))")

            case let .gone(why):
                sandbox.loadedItself = false
                crash(sandbox.run, "its page ended (\(why))")

            case .replaced, .destroyed:
                break
            }
        }

        return page
    }

    // A run whose code has not started in the time the core gives a launch has timed out.
    private func limitLaunch(_ id: String, _ number: Int) {
        let seconds = timeout.launch
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, let run = runOf(id), run.number == number, run.state == .launching else { return }
            send({ core in try await core.timedOut(id, run: number) }, "a timeout")
        }
    }

    // The run's end asked of its page, each of its lifecycles within its own limit. The core is told once the page
    // answered, its time ran out or the page is gone.
    private func stop(_ id: String, _ number: Int) {
        let sandbox = sandboxes[id]
        let page = sandbox?.page ?? hosted[id]?.page
        let limit = timeout.end * Double(sandbox?.lifecycles ?? 1)
        Task { [weak self] in
            if let page, let passage = self?.passage {
                _ = try? await passage.ask(page, on: Channels.DeckitRunner.stop, timeout: limit)
            }
            self?.send({ core in try await core.stopped(id, run: number) }, "a stop")
        }
    }

    private func crash(_ run: ModRun?, _ problem: String) {
        guard let run, run.state != .notRunning, runOf(run.mod) === run else { return }
        log.warn("\(run.mod): \(problem)")
        let (id, number) = (run.mod, run.number)
        send({ core in try await core.crashed(id, run: number, problem: problem) }, "a crash")
    }

    // A page that loaded again by itself runs again, in the document it loaded: the run it had ended with the
    // document it ran in. None runs again while the app quits.
    private func loadAgain(_ sandbox: Sandbox) async throws {
        await asked.value
        guard let run = sandbox.run, run.state != .launching else { return }
        sandbox.loadedItself = true
        defer { sandbox.loadedItself = false }
        let (id, number) = (run.mod, run.number)
        if run.state != .notRunning {
            try await ask { core in try await core.crashed(id, run: number, problem: "its page loaded again") }
        }
        if !ending { try await ask { core in try await core.load([id]) } }
    }

    // The sandbox of the mod a page's message is from, while `number` is its latest run's.
    private func sandbox(of page: any Page, run number: Int?) throws -> Sandbox? {
        let mod = try identity.mod(from: page)
        guard let sandbox = sandboxes[mod.id], number == nil || sandbox.run?.number == number else { return nil }
        return sandbox
    }

    private func listen() {
        passage.answer(Channels.DeckitRunner.load) { [weak self] _, page in
            guard let self, let sandbox = try sandbox(of: page, run: nil) else {
                throw CallError("no run of this page", kind: "REFUSED")
            }
            if sandbox.run?.state != .launching { try await loadAgain(sandbox) }
            sandbox.loadedItself = false
            guard let run = sandbox.run, run.state == .launching else {
                throw CallError(sandbox.run?.problem ?? "it does not launch", kind: "REFUSED")
            }
            // A document of a run that has not ended, replaced, is one the page loads by itself.
            identity.whenEnds(page) { [weak self, weak sandbox] ending in
                guard let self, let sandbox, runOf(run.mod) === run, run.state != .notRunning else { return }
                guard ending == .replaced || ending == .destroyed else { return }
                if ending == .replaced && sandbox.page === page { sandbox.loadedItself = true }
                crash(run, "its page went away")
            }
            sandbox.lifecycles = 1
            let source = try sandbox.mod.entry.map { entry in
                page.runsSource ? try String(contentsOf: entry, encoding: .utf8) : ""
            }

            var answer: [JSONName: JSONValue] = [
                "manifest": try JSONValue(encoding: sandbox.mod.manifest),
                "granted": .array(sandbox.granted.map(JSONValue.string)),
                "end": .number(timeout.end * 1000),
                "source": .string(source ?? ""),
                "run": .number(Double(run.number))
            ]
            if let carrier = page.carrier { answer["carrier"] = carrier }

            return .object(answer)
        }
        passage.hear(Channels.DeckitRunner.described) { [weak self] payload, page in
            guard let sandbox = try? self?.sandbox(of: page, run: payload["run"]?.number.map(Int.init)) else { return }
            sandbox.lifecycles = max(1, payload["lifecycles"]?.number.map(Int.init) ?? 1)
            sandbox.run?.report(summary: payload["summary"])
        }
        passage.hear(Channels.DeckitRunner.started) { [weak self] payload, page in
            guard let self, let mod = identity.mod(of: page), let number = payload["run"]?.number.map(Int.init) else {
                return
            }
            if let run = runOf(mod.id), run.number == number {
                run.report(summary: payload["summary"], contributions: payload["contributions"])
            }
            let contribution = Contribution(payload["contributions"])
            send({ core in try await core.started(mod.id, run: number, contributions: contribution) }, "a start")
        }
        passage.hear(Channels.DeckitRunner.problem) { [weak self] payload, page in
            guard let self, let mod = identity.mod(of: page), let number = payload["run"]?.number.map(Int.init) else {
                return
            }
            let problem = payload["problem"]?.text ?? ""
            send({ core in try await core.report(mod.id, run: number, problem: problem) }, "a problem")
        }
        passage.hear(Channels.DeckitRunner.notStarted) { [weak self] payload, page in
            guard let self, let mod = identity.mod(of: page), let number = payload["run"]?.number.map(Int.init) else {
                return
            }
            let problem = payload["problem"]?.text ?? ""
            send({ core in try await core.notStarted(mod.id, run: number, problem: problem) }, "a start refused")
        }
        // A run's own quit answers once its end is asked, not once it has ended: its code ends with it.
        passage.answer(Channels.DeckitRunner.quit) { [weak self] payload, page in
            guard let self else { return .null }
            let id = try identity.mod(from: page).id
            guard let run = runOf(id), run.number == payload["run"]?.number.map(Int.init) else { return .null }
            do {
                try await ask { core in try await core.unload([id]) }
            } catch {
                log.error("\(id) did not quit: \(error)")
            }

            return .null
        }
    }
}
