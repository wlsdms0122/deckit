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

    // MARK: - Private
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
