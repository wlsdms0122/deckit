//
//  NativeRunTests.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import Deck
import Deckit
import DeckitSystem
@testable import DeckitNative

// Native runs through the runner, each mod's main the fixture mod in the way the test names: its process stands for
// its page, from the launch to the end.
@MainActor
@Suite("NativeRun", .timeLimit(.minutes(1)))
struct NativeRunTests {
    // MARK: - Property
    // The kit's mod fixture, built beside the tests' bundle.
    private static let kit = Bundle(for: WebMaker.self).bundleURL.deletingLastPathComponent().appending(
        path: "DeckitKitModFixture"
    )

    private let root = FileManager.default.temporaryDirectory.appending(path: "native-run-tests-\(UUID().uuidString)")
    private let core = Core()
    private let identity = Identity()
    private let web = WebMaker()
    private let log: Log
    private let passage: Passage
    private let maker: NativeMaking
    // The services each runner carries its connections through, kept while the test lasts.
    private let services = Services()

    // MARK: - Initializer
    init() {
        log = Log(folder: root.appending(path: "logs"), name: "test")
        passage = Passage(identity: identity, log: log)
        maker = NativeMaking(maker: web, passage: passage, grace: .milliseconds(200), log: { _, _ in })
    }

    // MARK: - Test
    @Test("a native run launches as its process asks load and says it started, and its stop ends the process")
    func launchRuns() async throws {
        // Given
        let sut = try await runner(["a": "runs"])

        // When
        try await sut.launch("a")
        let run = try #require(sut.runOf("a"))
        let state = run.state
        let process = try #require(maker.processes("a").first)
        let alive = isAlive(process)
        try await sut.quit("a")

        // Then
        #expect(state == .running)
        #expect(alive)
        #expect(run.state == .notRunning)
        try await until { maker.processes("a").isEmpty }
        #expect(!isAlive(process))
    }

    // The run that did not launch ends with its page, and its sandbox gets a new one, made again by the maker.
    @Test("a mod without native is the page of the maker given")
    func webUnchanged() async throws {
        // Given
        let sut = try await runner(["w": nil], launch: 0.3)

        // When
        _ = await thrown { try await sut.launch("w") }

        // Then
        #expect(!web.asked.isEmpty && web.asked.allSatisfy { $0 == "w" })
        #expect(maker.processes("w").isEmpty)
    }

    @Test("a native mod that does not ask for system.main-process, or whose main is no executable, does not launch")
    func refusedLaunch() async throws {
        // Given
        let sut = try await runner(["a": "runs", "b": "runs"], permitted: ["b"])
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o644],
            ofItemAtPath: root.appending(path: "source/b/main").path(percentEncoded: false)
        )

        // When
        let unpermitted = await thrown { try await sut.launch("a") }
        let unexecutable = await thrown { try await sut.launch("b") }

        // Then
        #expect(unpermitted?.message.contains("a native mod runs only with system.main-process") == true)
        #expect(unexecutable?.message.contains("main is no executable in the mod's folder") == true)
        #expect(sut.runOf("a")?.state == .notRunning && sut.runOf("b")?.state == .notRunning)
    }

    @Test("a process that does not ask load in the launch time is ended with its run")
    func launchTimesOut() async throws {
        // Given
        let sut = try await runner(["a": "silent"], launch: 0.5)

        // When
        let error = await thrown { try await sut.launch("a") }

        // Then
        #expect(error != nil)
        #expect(sut.runOf("a")?.state == .notRunning)
        try await until { maker.processes("a").isEmpty }
    }

    @Test("a process that answers no stop in its end time is ended with its group, SIGKILL after the grace")
    func hangEnded() async throws {
        // Given
        let sut = try await runner(["a": "hang"], end: 0.3)
        try await sut.launch("a")
        let process = try #require(maker.processes("a").first)

        // When
        try await sut.quit("a")

        // Then
        #expect(sut.runOf("a")?.state == .notRunning)
        try await until { !isAlive(process) }
    }

    @Test("a process that ends unasked, or whose stream ends, crashes its run, and a relaunch is a new process")
    func crashRelaunches() async throws {
        // Given
        let sut = try await runner(["a": "crash", "b": "closes"])
        var told: [String] = []
        sut.observe { notification, run in told.append("\(run.mod) \(notification) \(run.number)") }
        for id in ["a", "b"] {
            try await sut.launch(id)
            let first = try #require(maker.processes(id).first)
            let crashed = try #require(sut.runOf(id))

            // When
            try await until { told.contains("\(id) didTerminate 1") }
            try await until { !isAlive(first) }
            try await sut.launch(id)
            let second = maker.processes(id).last

            // Then
            #expect(crashed.problem?.contains("its page ended") == true, "\(id)")
            #expect(second != nil && second != first, "\(id)")
        }
        await sut.end()
        await maker.endAll()
    }

    @Test("the app's quit ends every run, then every process left")
    func quitEndsAll() async throws {
        // Given
        let sut = try await runner(["a": "runs", "b": "hang"], end: 0.3)
        try await sut.launch("a")
        try await sut.launch("b")
        let processes = maker.processes("a") + maker.processes("b")

        // When
        await sut.end()
        await maker.endAll()

        // Then
        #expect(processes.count == 2)
        #expect(processes.allSatisfy { !isAlive($0) })
    }

    @Test("a mod made with the kit starts, ends at its stop in time, refuses with its problem, and relaunches")
    func kitRuns() async throws {
        // Given
        let sut = try await runner(["a": "kit runs", "b": "kit crash", "c": "kit refuses"])
        var told: [String] = []
        sut.observe { notification, run in told.append("\(run.mod) \(notification) \(run.number)") }

        // When
        try await sut.launch("a")
        let state = sut.runOf("a")?.state
        let process = try #require(maker.processes("a").first)
        let clock = ContinuousClock()
        let quitting = clock.now
        try await sut.quit("a")
        let quit = clock.now - quitting
        try await sut.launch("b")
        let first = try #require(maker.processes("b").first)
        try await until { told.contains("b didTerminate 1") }
        try await sut.launch("b")
        let second = maker.processes("b").last
        let refusal = await thrown { try await sut.launch("c") }

        // Then
        #expect(state == .running)
        #expect(quit < .seconds(2))
        try await until { !isAlive(process) }
        #expect(second != nil && second != first)
        #expect(refusal != nil)
        #expect(sut.runOf("c")?.problem == "its start threw: it refuses")
        await sut.end()
        await maker.endAll()
    }

    @Test("a mod made with the kit keeps its records across a relaunch and hears the event it says")
    func kitHandle() async throws {
        // Given
        let sut = try await runner(["d": "kit handle"])
        let records = Records(core: core, passage: passage, identity: identity)
        let events = Events(core: core, passage: passage, identity: identity, runner: sut, log: log)

        // When
        try await sut.launch("d")
        let heard = try await record("d", "heard")
        try await sut.quit("d")
        try await sut.launch("d")
        let count = try await record("d", "count", .number(2))

        // Then
        #expect(heard == .array([.string("hi")]))
        #expect(count == .number(2))
        withExtendedLifetime((records, events)) {}
        await sut.end()
        await maker.endAll()
    }

    // MARK: - Private
    // A runner over the mods named, each native with the fixture in the mode given, the kit's for a mode `kit <mode>`,
    // or a web mod for none; each native one asks for system.main-process unless `permitted` leaves it out.
    private func runner(
        _ mods: [String: String?],
        permitted: Set<String>? = nil,
        launch: TimeInterval = 20,
        end: TimeInterval = 5
    ) async throws -> Runner {
        let fixture = try #require(Bundle.module.url(forResource: "mod", withExtension: "sh"))
        for (id, mode) in mods {
            let folder = root.appending(path: "source").appending(path: id)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var manifest = "id = \"\(id)\"\nversion = \"1.0.0\"\napi = \"1.0.0\"\nmain = \"main\"\n"
            if let mode {
                manifest += "native = true\n"
                if permitted?.contains(id) ?? true {
                    manifest += "[permissions]\n\"system.main-process\" = \"to test\"\n"
                }
                let main = folder.appending(path: "main")
                let run = if mode.hasPrefix("kit ") {
                    "'\(Self.kit.path(percentEncoded: false))' \(mode.dropFirst(4))"
                } else {
                    "/bin/sh '\(fixture.path(percentEncoded: false))' \(mode)"
                }
                let script = "#!/bin/sh\nexec \(run)\n"
                try Data(script.utf8).write(to: main)
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o755],
                    ofItemAtPath: main.path(percentEncoded: false)
                )
            } else {
                try Data("// \(id)".utf8).write(to: folder.appending(path: "main"))
            }
            try Data(manifest.utf8).write(to: folder.appending(path: "manifest.toml"))
        }
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [],
            sources: [root.appending(path: "source")],
            api: try #require(Version("1.0.0")),
            permissions: [MainProcess.permission],
            fields: [NativeMaking.field]
        )
        _ = try await core.readCatalog()
        let runner = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker,
            timeout: RunTimeout(launch: launch, end: end),
            log: log
        )
        services.kept.append(
            Connections(core: core, passage: passage, identity: identity, runner: runner, requests: Requests())
        )

        return runner
    }

    // The record `key` of `mod` once one is kept, and `value` where one is given.
    private func record(_ mod: String, _ key: String, _ value: JSONValue? = nil) async throws -> JSONValue {
        while true {
            if let text = try await core.readRecord(mod: mod, key: key) {
                let kept = try JSONValue(data: Data(text.utf8))
                if value == nil || kept == value { return kept }
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private func isAlive(_ process: pid_t) -> Bool {
        kill(process, 0) == 0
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

@MainActor
private final class Services {
    var kept: [AnyObject] = []
}

// Makes a page for each web mod that never loads, keeping which mods it was asked for.
@MainActor
private final class WebMaker: PageMaker {
    private(set) var asked: [String] = []

    func page(for mod: Mod) -> any Page {
        asked.append(mod.manifest.id)
        return Unloaded()
    }
}

@MainActor
private final class Unloaded: Page {
    weak var listener: (any PageListener)?
    var isGone = false

    func load() {}
    func tell(_ message: JSONValue) {}
    func close() {
        isGone = true
    }
}
