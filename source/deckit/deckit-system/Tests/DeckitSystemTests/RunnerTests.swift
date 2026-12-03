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
// mod, are read in place.
@MainActor
@Suite("Runner", .serialized)
struct RunnerTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "runner-tests-\(UUID().uuidString)")
    private let core = Core()
    private let identity = Identity()
    private let maker = FakeMaker()

    // MARK: - Initializer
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

    // MARK: - Private
    private func runner(end: TimeInterval = 5) async throws -> Runner {
        for id in ["a", "b", "c"] {
            let folder = root.appending(path: "source").appending(path: id)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let background = id == "c" ? "background = \"to test\"\n" : ""
            let manifest = "id = \"\(id)\"\nversion = \"1.0.0\"\napi = \"1.0.0\"\nmain = \"main.js\"\n" + background
            try Data(manifest.utf8).write(to: folder.appending(path: "manifest.toml"))
            try Data("// \(id)".utf8).write(to: folder.appending(path: "main.js"))
        }
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [],
            sources: [root.appending(path: "source")],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        _ = try await core.readCatalog()
        let log = Log(folder: root.appending(path: "logs"), name: "test")
        let passage = Passage(identity: identity, log: log)

        return Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker,
            timeout: RunTimeout(launch: 20, end: end),
            log: log
        )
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
