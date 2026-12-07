//
//  RunnerTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deck
import Deckit
import DeckitWire
@testable import DeckitSystem

// The runner doing the core's effects on pages that stand in for a mod's: each page, as it loads, asks what it runs
// and says it started, as a mod's page does, unless the test says otherwise. The mods `a`, `b` and `c`, a background
// mod, are read in place, `b` using the interface `x/api`.
@MainActor
@Suite("Runner", .serialized)
struct RunnerTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "runner-tests-\(UUID().uuidString)")
    private let core = Core()
    private let identity = Identity()
    private let maker = FakeMaker()
    private let log: Log
    private let passage: Passage

    // MARK: - Initializer
    init() {
        log = Log(folder: root.appending(path: "logs"), name: "test")
        passage = Passage(identity: identity, log: log)
    }

    // MARK: - Test
    @Test("a launch opens the mod's page, loads it, and resolves once its page said it started")
    func launchRuns() async throws {
        // Given
        let sut = try await runner()
        var told: [String] = []
        sut.observe { notification, run in told.append("\(notification) \(run.mod) \(run.number)") }

        // When
        try await sut.launch("a")

        // Then
        let run = try #require(sut.runOf("a"))
        #expect(run.state == .running)
        #expect(run.launchedAt != nil)
        #expect(told == ["willLaunch a 1", "didLaunch a 1"])
        #expect(maker.pages["a"]?.first?.loads == 1)
        #expect(identity.mod(of: try #require(maker.pages["a"]?.first)) == PageMod(id: "a", granted: []))
        #expect(maker.loaded["a"]?.members?["run"] == .number(1))
        #expect(maker.loaded["a"]?.members?["source"] == .string("// a"))
    }

    @Test("an unload asks the page to stop and tells the core once it answered, or once its time ran out")
    func unloadStops() async throws {
        // Given
        let sut = try await runner(end: 0.2)
        try await sut.launch("a")
        try await sut.launch("b")
        maker.answersStop["b"] = false
        let a = try #require(sut.runOf("a"))
        let b = try #require(sut.runOf("b"))

        // When
        let started = Date()
        try await sut.unload(["a"])
        let answered = Date().timeIntervalSince(started)
        try await sut.unload(["b"])
        let ranOut = Date().timeIntervalSince(started) - answered

        // Then
        #expect(a.state == .notRunning && !a.failed)
        #expect(b.state == .notRunning)
        #expect(answered < 0.2)
        #expect(ranOut >= 0.2)
        #expect(maker.pages["a"]?.first?.messages.contains { message in
            message.members?["channel"] == .string("deckit-shell:mod-stop")
        } == true)
    }

    @Test("a page whose process ended crashes its run, saying why")
    func pageGoneCrashes() async throws {
        // Given
        let sut = try await runner()
        try await sut.launch("a")
        let run = try #require(sut.runOf("a"))
        let page = try #require(maker.pages["a"]?.first)

        // When
        page.isGone = true
        page.listener?.page(page, ended: .gone("oom"))
        try await until { run.state == .notRunning }

        // Then
        #expect(run.failed)
        #expect(run.problem == "its page ended (oom)")
    }

    @Test("a launch whose page says its mod did not start is refused as the run is")
    func notStartedIsRefused() async throws {
        // Given
        let sut = try await runner()
        maker.starts["a"] = false

        // When
        let refusal = await thrown { try await sut.launch("a") }

        // Then
        #expect(refusal?.stage == "launch")
        #expect(sut.runOf("a")?.state == .notRunning)
        #expect(sut.runOf("a")?.problem == "it threw")
    }

    @Test("a mod's own quit ends its run, and what an older run asks is not the latest's")
    func modQuits() async throws {
        // Given
        let sut = try await runner()
        try await sut.launch("a")
        let page = try #require(maker.pages["a"]?.first)
        let run = try #require(sut.runOf("a"))

        // When
        let older = await page.ask("deckit-shell:mod-quit", .object(["run": .number(7)]))
        let stillRunning = run.state
        let quit = await page.ask("deckit-shell:mod-quit", .object(["run": .number(1)]))
        try await until { run.state == .notRunning }

        // Then
        #expect(older == .object(["value": .null]))
        #expect(stillRunning == .running)
        #expect(quit == .object(["value": .null]))
    }

    @Test("a background mod whose run fails is launched again by the core until its relaunch limit, and a launch then")
    func failedRelaunches() async throws {
        // Given
        let sut = try await runner()
        try await sut.start()
        let page = try #require(maker.pages["c"]?.first)

        // When
        for number in 1...5 {
            let run = try #require(sut.runOf("c"))
            #expect(run.number == number && run.state == .running)
            page.listener?.page(page, ended: .gone("oom"))
            try await until { run.state == .notRunning && (number == 5 || sut.runOf("c")?.state == .running) }
        }
        let limited = try #require(sut.runOf("c"))
        try await sut.launch("c")

        // Then
        #expect(limited.number == 5 && limited.failed)
        #expect(limited.refusal?.kind == "RELAUNCH_LIMIT")
        #expect(sut.runOf("c")?.number == 6 && sut.runOf("c")?.state == .running)
        #expect(maker.pages["c"]?.count == 1 && page.loads == 6)
    }

    @Test("a mod relaunched ends, then launches, its runs saying meanwhile that it loads again")
    func relaunchEndsThenLaunches() async throws {
        // Given
        let sut = try await runner()
        try await sut.launch("a")
        var told: [String] = []
        sut.observe { notification, run in told.append("\(notification) \(run.number) \(run.relaunches)") }

        // When
        try await sut.relaunch(["a"])

        // Then
        #expect(told == ["willTerminate 1 true", "didTerminate 1 true", "willLaunch 2 true", "didLaunch 2 true"])
        #expect(sut.runOf("a")?.relaunches == false)
        #expect(sut.runOf("a")?.state == .running)
    }

    @Test("every mod with a sandbox relaunched ends and loads again")
    func relaunchAll() async throws {
        // Given
        let sut = try await runner()
        try await sut.launch("a")
        try await sut.launch("b")

        // When
        try await sut.relaunchAll()

        // Then
        #expect(sut.runOf("a")?.number == 2 && sut.runOf("a")?.state == .running)
        #expect(sut.runOf("b")?.number == 2 && sut.runOf("b")?.state == .running)
        #expect(sut.runs().allSatisfy { run in !run.relaunches })
    }

    @Test("a catalog change asks the core what the owners come to, delivering it, and loads no mod new to it")
    func catalogChangeReconnects() async throws {
        // Given
        let sut = try await runner()
        let events = Events(core: core, passage: passage, identity: identity, runner: sut, log: log)
        try await sut.launch("a")
        try await sut.launch("b")
        let page = try #require(maker.pages["b"]?.first)
        let names: JSONValue = .array([.string("x/api:owner-changed")])
        page.tell("deckit-shell:event-listen", .object(["run": .number(1), "names": names]))
        try await Task.sleep(for: .milliseconds(100))
        var told: [String] = []
        sut.observe { notification, run in told.append("\(notification) \(run.mod) \(run.number)") }

        // When
        try write("d", "[interfaces]\nprovides = { \"x/api\" = [1] }\n")
        try await sut.reconcile(try await core.readCatalog())

        // Then
        withExtendedLifetime(events) {}
        let delivered = page.messages.filter { message in message.members?["channel"] == .string("deckit-shell:event") }
            .map { message in message.members?["payload"] }
        #expect(delivered == [.object(["name": .string("x/api:owner-changed"), "args": .array([])])])
        #expect(told.isEmpty)
        #expect(sut.runOf("d") == nil)
        #expect(sut.runOf("a")?.state == .running && sut.runOf("b")?.state == .running)
    }

    @Test("a catalog change ends a mod that left, and a changed mod that ran goes and loads again")
    func catalogChangeReloads() async throws {
        // Given
        let sut = try await runner()
        try await sut.launch("a")
        try await sut.launch("b")
        var told: [String] = []
        sut.observe { notification, run in told.append("\(notification) \(run.mod) \(run.number) \(run.relaunches)") }

        // When
        try FileManager.default.removeItem(at: root.appending(path: "source").appending(path: "a"))
        try write("b", version: "2.0.0")
        try await sut.reconcile(try await core.readCatalog())

        // Then
        #expect(sut.runOf("a") == nil)
        #expect(sut.runOf("b")?.number == 2 && sut.runOf("b")?.state == .running)
        #expect(told.filter { line in line.hasPrefix("will") }.sorted() == [
            "willLaunch b 2 true", "willTerminate a 1 false", "willTerminate b 1 true"
        ])
        #expect(sut.mod(of: "b")?.manifest.version == "2.0.0")
        #expect(maker.pages["b"]?.last?.loads == 1)
    }

    @Test("the end asks every run to end and returns once each has, in its own time, no mod launching meanwhile")
    func endWaitsForRuns() async throws {
        // Given
        let sut = try await runner(end: 0.3)
        try await sut.launch("a")
        try await sut.launch("b")
        maker.answersStop["b"] = false
        let a = try #require(sut.runOf("a"))
        let b = try #require(sut.runOf("b"))

        // When
        let started = Date()
        let ending = Task { await sut.end() }
        try await until { a.state == .notRunning }
        let meanwhile = await thrown { try await sut.launch("a") }
        let bMeanwhile = b.state
        await ending.value
        let took = Date().timeIntervalSince(started)
        try await sut.launch("a")

        // Then
        #expect(meanwhile == CallError("a does not launch while the app quits", kind: "NOT_LAUNCHED", stage: "launch"))
        #expect(bMeanwhile == .terminating)
        #expect(b.state == .notRunning && took >= 0.3)
        #expect(sut.runOf("a")?.number == 2 && sut.runOf("a")?.state == .running)
    }

    @Test("two ends at once hold off launches until both have returned")
    func endsAtOnce() async throws {
        // Given
        let sut = try await runner(end: 0.3)
        try await sut.launch("a")
        maker.answersStop["a"] = false

        // When
        let first = Task { await sut.end(); return await thrown { try await sut.launch("a") } }
        let second = Task { await sut.end() }
        let meanwhile = await first.value
        await second.value
        try await sut.launch("a")

        // Then
        #expect(meanwhile == CallError("a does not launch while the app quits", kind: "NOT_LAUNCHED", stage: "launch"))
        #expect(sut.runOf("a")?.number == 2 && sut.runOf("a")?.state == .running)
    }

    @Test("a problem kept against a run is told, and its latest launched run is kept while its mod is in the catalog")
    func problemAndLaunched() async throws {
        // Given
        let sut = try await runner()
        var problems: [String] = []
        sut.onProblem { run in problems.append("\(run.mod) \(run.number) \(run.problem ?? "")") }
        try await sut.launch("a")
        let run = try #require(sut.runOf("a"))
        let page = try #require(maker.pages["a"]?.first)

        // When
        page.tell("deckit-shell:mod-problem", .object(["run": .number(1), "problem": .string("it slipped")]))
        try await until { !problems.isEmpty }
        try await sut.quit("a")
        let ended = sut.launchedOf("a")
        try await sut.reconcile(try await core.readCatalog().filter { mod in mod.manifest.id != "a" })

        // Then
        #expect(problems == ["a 1 it slipped"])
        #expect(ended === run && run.state == .notRunning)
        #expect(sut.launchedOf("a") == nil)
    }

    // MARK: - Private
    private func runner(end: TimeInterval = 5) async throws -> Runner {
        try write("a")
        try write("b", "[interfaces]\nuses = { \"x/api\" = 1 }\n")
        try write("c", "background = \"to test\"\n")
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [],
            sources: [root.appending(path: "source")],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        _ = try await core.readCatalog()

        return Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker,
            timeout: RunTimeout(launch: 20, end: end),
            log: log
        )
    }

    // The mod `id` read in place at `version`, its manifest ending in `rest`.
    private func write(_ id: String, _ rest: String = "", version: String = "1.0.0") throws {
        let folder = root.appending(path: "source").appending(path: id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let manifest = "id = \"\(id)\"\nversion = \"\(version)\"\napi = \"1.0.0\"\nmain = \"main.js\"\n" + rest
        try Data(manifest.utf8).write(to: folder.appending(path: "manifest.toml"))
        try Data("// \(id)".utf8).write(to: folder.appending(path: "main.js"))
    }

    private func until(_ done: () -> Bool) async throws {
        while !done() { try await Task.sleep(for: .milliseconds(10)) }
    }

    private func thrown(_ call: () async throws -> Void) async -> CallError? {
        do {
            try await call()
            return nil
        } catch {
            return error as? CallError
        }
    }
}
