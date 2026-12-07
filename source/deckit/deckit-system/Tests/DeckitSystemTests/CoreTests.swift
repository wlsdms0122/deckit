//
//  CoreTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
@testable import Deck
@testable import Deckit
import DeckitSystem

// What each call of the core answers and refuses: the mods `a` and `b` read in place, `b` using `a/api`, `c` shipped
// as a system mod, and `d` spare.
@Suite("Core")
struct CoreTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "core-tests-\(UUID().uuidString)")
    private let sut = Core()

    // MARK: - Initializer
    // MARK: - Test
    @Test("initialize answers where deck keeps the mods and their data, a run's times and the seats' settings")
    func initializeAnswersFoldersAndTimes() async throws {
        // Given
        // When
        let result = try await initialize()

        // Then
        #expect(result.mods.path(percentEncoded: false).hasSuffix("/home/mods/"))
        #expect(result.data.path(percentEncoded: false).hasSuffix("/home/data/"))
        #expect(result.timeout.launch == 20)
        #expect(result.timeout.end == 5)
        #expect(result.seats == SeatSettings(idleTime: 300, asking: false))
        #expect(await sut.initialized)
    }

    @Test("a call before initialize is refused, and initialize twice is refused")
    func initializeComesFirstAndOnce() async throws {
        // Given
        // When
        let before = await refusal { try await sut.recordKeys(mod: "a") }
        _ = try await initialize()
        let twice = await refusal { try await initialize() }

        // Then
        #expect(before as? CoreError == .notInitialized)
        #expect(twice as? CoreError == .initializedTwice)
    }

    @Test("a record written is read back, listed by its key and removed; one never written is read as none")
    func recordRoundTrips() async throws {
        // Given
        _ = try await initialize()

        // When
        try await sut.writeRecord(mod: "a", key: "tabs", text: #"[1,"a"]"#)
        let read = try await sut.readRecord(mod: "a", key: "tabs")
        let keys = try await sut.recordKeys(mod: "a")
        try await sut.removeRecord(mod: "a", key: "tabs")
        let removed = try await sut.readRecord(mod: "a", key: "tabs")
        let refused = await refusal { try await sut.writeRecord(mod: "a", key: "", text: "") }

        // Then
        #expect(read == #"[1,"a"]"#)
        #expect(keys == ["tabs"])
        #expect(removed == nil)
        #expect(refused?.kind == "INVALID_ARGUMENT")
    }

    @Test("state written is read back by all")
    func stateRoundTrips() async throws {
        // Given
        _ = try await initialize()

        // When
        try await sut.writeState(folder: "shell", key: "theme", text: #""dark""#)
        let all = try await sut.allState()

        // Then
        #expect(all.contains(StateEntry(folder: "shell", key: "theme", text: #""dark""#)))
    }

    @Test("what the app ships is installed, then read with the mods read in place, and their files read")
    func catalogIsRead() async throws {
        // Given
        _ = try await initialize()

        // When
        let reports = try await sut.installShipped()
        let mods = try await sut.readCatalog()
        let interfaces = try await sut.interfaces()
        let file = try await sut.readFile("main.js", in: "a")
        let outside = try await sut.readFile("../b/main.js", in: "a")

        // Then
        #expect(reports.map(\.id) == ["c"])
        #expect(reports.map(\.outcome) == [.installed])
        #expect(mods.map(\.manifest.id) == ["c", "a", "b"])
        #expect(interfaces.map(\.interface) == ["a/api"])
        #expect(file == "// a")
        #expect(outside == nil)
    }

    @Test("a mod is installed from an absolute path and removed; a relative one is refused as no mod, at read")
    func modIsInstalledAndRemoved() async throws {
        // Given
        _ = try await initialize()
        let spare = root.appending(path: "spare/d").path(percentEncoded: false)

        // When
        let dryRun = try await sut.install(from: spare, dryRun: true)
        let installed = try await sut.install(from: spare, dryRun: false)
        let removed = try await sut.remove("d")
        let relative = await refusal { try await sut.install(from: "spare/d", dryRun: false) }

        // Then
        #expect(dryRun.manifest.id == "d")
        #expect(!installed.replaces)
        #expect(removed)
        #expect(relative?.kind == "NOT_LOADABLE")
        #expect(relative?.stage == "read")
    }

    @Test("a challenge is answered in base64 with the schemes it may be signed by; an unknown key is not authenticated")
    func authenticationChallengesAndRefuses() async throws {
        // Given
        _ = try await initialize()
        let nonce = Data(repeating: 7, count: 32)

        // When
        let challenge = try await sut.challenge(transport: "t1", nonce: nonce, binding: Data())
        let verified = await refusal {
            try await sut.verify(
                transport: "t1",
                principal: "fable",
                scheme: "ed25519",
                key: Data(repeating: 1, count: 32),
                signature: Data(repeating: 2, count: 64)
            )
        }
        try await sut.close(transport: "t1")

        // Then
        #expect(Data(base64Encoded: challenge.challenge) != nil)
        #expect(challenge.schemes == ["ed25519"])
        #expect(verified?.kind == "NOT_AUTHENTICATED")
    }

    @Test("calls asked one after another are answered in the order asked")
    func callsAreAnsweredInOrder() async throws {
        // Given
        _ = try await initialize()

        // When
        for index in 0 ..< 50 {
            try await sut.writeRecord(mod: "a", key: "last", text: "\(index)")
        }

        // Then
        #expect(try await sut.readRecord(mod: "a", key: "last") == "49")
    }

    @Test("a run is opened, launched, started, ended and killed by the effects the runner answers, and fails to start")
    func runnerAnswersEffects() async throws {
        // Given
        try await initializeAndRead()

        // When
        let load = try await sut.load(["a"])
        let started = try await sut.started("a", run: 1, contributions: contributions)
        let problem = try await sut.report("a", run: 1, problem: "slow")
        let unload = try await sut.unload(["a"])
        let stopped = try await sut.stopped("a", run: 1)
        _ = try await sut.load(["b"])
        let notStarted = try await sut.notStarted("b", run: 1, problem: "threw")
        let quit = await refusal { try await sut.quit("x", by: nil) }

        // Then
        #expect(load.map(\.line) == ["open a", "tell willLaunch a 1 launching", "loadPage a"])
        #expect(load.first?.found?.manifest.id == "a")
        #expect(started.map(\.line) == ["tell didLaunch a 1 running"])
        #expect(problem.map(\.line) == ["keep a 1 slow"])
        #expect(unload.map(\.line) == ["tell willTerminate a 1 terminating", "stop a 1"])
        #expect(stopped.map(\.line) == ["tell didTerminate a 1 notRunning", "kill a"])
        #expect(notStarted.map(\.line) == ["tell didFailToLaunch b 1 notRunning", "kill b"])
        #expect(notStarted.first?.refusal?.kind == "NOT_LAUNCHED")
        #expect(notStarted.first?.refusal?.stage == "launch")
        #expect(quit?.kind == "NOT_INSTALLED")
    }

    @Test("a lifecycle begun is connected to the exports it uses, routed both ways, and hears what its job names")
    func connectionsAndEventsAreAnswered() async throws {
        // Given
        try await initializeAndRead()
        _ = try await sut.load(["a", "b"])
        _ = try await sut.begin("a", run: 1, lifecycle: 0)
        _ = try await sut.started("a", run: 1, contributions: contributions)

        // When
        let begun = try await sut.begin("b", run: 1, lifecycle: 0)
        let toService = try await sut.route(from: "b", run: 1, connection: 1)
        let toClient = try await sut.route(from: "a", run: 1, connection: 1)
        let notAnEnd = await refusal { try await sut.route(from: "c", run: 1, connection: 1) }
        let second = try await sut.begin("b", run: 1, lifecycle: 1)
        try await sut.refuse(2)
        let ended = try await sut.ended("b", run: 1, lifecycle: 1)
        let reach = await refusal { try await sut.reach("a", from: "b", run: 1, lifecycle: 0) }
        try await sut.listen("b", run: 1, names: ["a:saved", "a/api:changed"])
        let event = try await sut.emit("saved", from: "a", run: 1)
        let signal = try await sut.emit("a/api:changed", from: "a", run: 1)

        // Then
        #expect(begun.map(\.line) == ["1 a/api b#1@0 -> a#1@0"])
        #expect(toService == Endpoint(principal: "a", run: 1, lifecycle: 0))
        #expect(toClient == Endpoint(principal: "b", run: 1, lifecycle: 0))
        #expect(notAnEnd?.kind == "NOT_AN_END")
        #expect(second.map(\.line) == ["2 a/api b#1@1 -> a#1@0"])
        #expect(ended.isEmpty)
        #expect(reach?.kind == "NOT_PERMITTED")
        #expect(event == EventDelivery(name: "a:saved", listeners: []))
        #expect(signal == EventDelivery(name: "a/api:changed", listeners: ["b"]))
    }

    @Test("a user is added and listed, a mod's id is refused as a user, and a user removed is no user")
    func usersAreAddedAndRemoved() async throws {
        // Given
        try await initializeAndRead()

        // When
        try await sut.addUser(User(id: "u", name: "User"))
        let mod = await refusal { try await sut.addUser(User(id: "a", name: "A")) }
        let users = try await sut.users()
        let removed = try await sut.removeUser("u")
        let again = await refusal { try await sut.removeUser("u") }

        // Then
        #expect(mod?.kind == "REFUSED")
        #expect(users == [User(id: "u", name: "User")])
        #expect(removed.isEmpty)
        #expect(again?.kind == "NOT_FOUND")
        #expect(try await sut.users().isEmpty)
    }

    @Test("a user sits at the local seat once, the seats' settings are changed by what is given, and nothing waits")
    func seatsAreOpenedAndSet() async throws {
        // Given
        try await initializeAndRead()
        let user = User(id: "u", name: "User")
        try await sut.addUser(user)

        // When
        let seat = try await sut.openLocalSeat(for: "u")
        let twice = await refusal { try await sut.openLocalSeat(for: "u") }
        let seats = try await sut.seats()
        let unchanged = try await sut.setSeatSettings(idleTime: nil, asking: nil)
        let asking = try await sut.setSeatSettings(idleTime: nil, asking: true)
        let negative = await refusal { try await sut.setSeatSettings(idleTime: -1, asking: nil) }
        let both = try await sut.setSeatSettings(idleTime: 45, asking: false)
        let reserved = await refusal { try await sut.writeState(folder: nil, key: "seats", text: "{}") }
        let answer = await refusal { try await sut.answer(transport: "t1", allow: true) }

        // Then
        #expect(seat == Seat(id: "local", user: user, local: true))
        #expect(twice?.kind == "ALREADY_RUNNING")
        #expect(seats == [seat])
        #expect(unchanged == SeatSettings(idleTime: 300, asking: false))
        #expect(asking == SeatSettings(idleTime: 300, asking: true))
        #expect(negative?.kind == "INVALID_ARGUMENT")
        #expect(both == SeatSettings(idleTime: 45, asking: false))
        #expect(reserved?.kind == "RESERVED")
        #expect(answer?.kind == "NOT_FOUND")
    }

    @Test("a listed mod's storage is counted, and what is erased stays uncleared until it is cleared")
    func storageIsCountedAndErased() async throws {
        // Given
        try await initializeAndRead()
        try await sut.writeRecord(mod: "a", key: "tabs", text: "[1]")

        // When
        let usage = try await sut.usage("a")
        let unlisted = await refusal { try await sut.usage("x") }
        try await sut.erase("a")
        let erased = try await sut.usage("a")
        let uncleared = try await sut.uncleared()
        try await sut.cleared("a")

        // Then
        #expect(usage.records.count == 1)
        #expect(usage.data.count == 0)
        #expect(unlisted?.kind == "NOT_INSTALLED")
        #expect(erased.records.count == 0)
        #expect(uncleared == ["a"])
        #expect(try await sut.uncleared().isEmpty)
    }

    // MARK: - Private
    // `a`'s exports for `a/api`, opened in its first lifecycle.
    private var contributions: Contribution {
        Contribution(exportedIn: ["a/api": 0], awaits: [:])
    }

    // The core initialized, with the catalog read as the calls that run or count a mod ask it.
    private func initializeAndRead() async throws {
        _ = try await initialize()
        _ = try await sut.readCatalog()
    }

    private func initialize() async throws -> InitializeResult {
        try writeMod("a", in: "source", adding: "[interfaces]\nprovides = { \"a/api\" = [1] }")
        try writeMod("b", in: "source", adding: "[interfaces]\nuses = { \"a/api\" = 1 }")
        try writeMod("c", in: "ship", adding: "[permissions]\n\"deckit.mods\" = \"to test\"")
        try writeMod("d", in: "spare")
        return try await sut.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [ShippedMod(folder: root.appending(path: "ship/c"), system: true)],
            sources: [root.appending(path: "source")],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
    }

    private func refusal(_ call: () async throws -> some Any) async -> (any Refusal)? {
        do {
            _ = try await call()
            return nil
        } catch {
            return error as? any Refusal
        }
    }

    private func writeMod(_ id: String, in folder: String, adding extra: String = "") throws {
        let location = root.appending(path: folder).appending(path: id)
        try FileManager.default.createDirectory(at: location, withIntermediateDirectories: true)
        let manifest = """
            id = "\(id)"
            name = "\(id.uppercased())"
            version = "1.0.0"
            api = "1.0.0"
            main = "main.js"
            """ + (extra.isEmpty ? "" : "\n" + extra)
        try Data(manifest.utf8).write(to: location.appending(path: "manifest.toml"))
        try Data("// \(id)".utf8).write(to: location.appending(path: "main.js"))
    }
}
