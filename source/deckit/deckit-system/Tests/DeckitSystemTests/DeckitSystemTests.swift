//
//  DeckitSystemTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deckit
import DeckitSystem

@Suite("DeckitSystem")
struct DeckitSystemTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "system-tests-\(UUID().uuidString)")

    // MARK: - Initializer
    // MARK: - Test
    @Test("deckit's folder is ~/.config/<id> where none is given, and its logs are in it")
    func homeIsUnderTheUsersConfig() {
        // Given
        // When
        let sut = Home(folder: nil, id: "deckit", user: URL(filePath: "/Users/fable", directoryHint: .isDirectory))

        // Then
        #expect(sut.folder.path(percentEncoded: false) == "/Users/fable/.config/deckit/")
        #expect(sut.logs.path(percentEncoded: false) == "/Users/fable/.config/deckit/logs/")
    }

    @Test("the system's log is a line an entry in <id>.log in deckit's logs, where it came from and its level on it")
    func logWritesALineAnEntry() throws {
        // Given
        let sut = DeckitSystem(id: "deckit", home: root)

        // When
        sut.log.info("start")
        sut.log.error("one\ntwo", from: "notes")

        // Then
        let lines = try String(contentsOf: root.appending(path: "logs/deckit.log"), encoding: .utf8)
            .split(separator: "\n")
        #expect(lines.count == 2)
        #expect(lines[0].hasSuffix(" [main] info: start"))
        #expect(lines[1].hasSuffix(" [notes] error: one\\ntwo"))
    }

    @Test("a log past its limit is moved aside to <name>.1.log and begun again")
    func logIsMovedAside() throws {
        // Given
        let sut = Log(folder: root, name: "deckit", limit: 100)

        // When
        sut.info(String(repeating: "a", count: 120))
        sut.info("after")

        // Then
        let aside = try String(contentsOf: root.appending(path: "deckit.1.log"), encoding: .utf8)
        let kept = try String(contentsOf: root.appending(path: "deckit.log"), encoding: .utf8)
        #expect(aside.contains(String(repeating: "a", count: 120)))
        #expect(kept.hasSuffix(" [main] info: after\n"))
    }

    @Test("the system starts the core in deckit's folder")
    func startInitializesTheCoreInHome() async throws {
        // Given
        let sut = DeckitSystem(id: "deckit", home: root)

        // When
        let result = try await sut.start(
            ship: [],
            sources: [],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )

        // Then
        #expect(result.mods.path(percentEncoded: false).hasPrefix(root.path(percentEncoded: false)))
        #expect(await sut.core.initialized)
    }

    // MARK: - Private
}
