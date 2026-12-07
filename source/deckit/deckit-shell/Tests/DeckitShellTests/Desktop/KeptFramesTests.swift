//
//  KeptFramesTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import Deck
import Deckit
import DeckitSystem
@testable import DeckitShell

// The frames the desktop keeps in the shell's state, over a core in a temporary folder, each run a core of its own.
@Suite("Kept frames")
@MainActor
struct KeptFramesTests {
    // MARK: - Property
    private let home = FileManager.default.temporaryDirectory.appending(
        path: "kept-frames-\(UUID().uuidString)",
        directoryHint: .isDirectory
    )
    private var file: URL { home.appending(path: "state/shell/window-frames.json") }

    // MARK: - Test
    @Test("a frame is kept in the shell's state by mod and name with its level, and read on the next run",
          .timeLimit(.minutes(1)))
    func keptAcrossRuns() async throws {
        // Given
        let other = JSONValue.object(["main": Self.frame("overlay", 1, 2, 3, 4)])
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"mod-b":{"main":{"level":"overlay","x":1,"y":2,"width":3,"height":4}}}"#.utf8).write(to: file)
        let (first, _) = try await run()
        open(first, 1, mod: "mod-a")
        first.resize(1, Size(width: 400, height: 250))
        first.close(1)
        try await until { (try? Self.read(file))?["mod-a"] != nil }

        // When
        let (second, _) = try await run()
        open(second, 2, mod: "mod-a")
        open(second, 3, mod: "mod-b")

        // Then
        let left = Self.frame("normal", 490, 200, 400, 250)
        #expect(
            try Self.read(file) == .object(["mod-a": .object(["main": left]), "mod-b": other]),
            "a frame is kept by mod and name with its level, a frame of another level kept as it was"
        )
        #expect(
            second.windowsNow().first { $0.id == 2 }?.frame == Rect(x: 490, y: 200, width: 400, height: 250),
            "a window opens where its mod left the window of its name in the run before"
        )
        #expect(
            second.windowsNow().first { $0.id == 3 }?.frame.width == 300,
            "a frame left at another level is not where a normal window opens"
        )
    }

    @Test("a mod's frames are forgotten once the shell's state keeps that", .timeLimit(.minutes(1)))
    func forgotten() async throws {
        // Given
        let (desktop, _) = try await run()
        open(desktop, 1, mod: "mod-a")
        desktop.resize(1, Size(width: 400, height: 250))
        desktop.close(1)
        try await until { (try? Self.read(file))?["mod-a"] != nil }

        // When
        try await desktop.forgetFramesOf("mod-a")
        let (next, _) = try await run()

        // Then
        #expect(try Self.read(file) == .object([:]), "the mod's frames are gone from the state")
        #expect(!desktop.keepsFramesOf("mod-a") && !next.keepsFramesOf("mod-a"), "no frame of the mod is kept")
    }

    @Test("a state not read keeps no frame, and refuses to forget one", .timeLimit(.minutes(1)))
    func notRead() async throws {
        // Given
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        open(desktop, 1, mod: "mod-a")
        desktop.resize(1, Size(width: 400, height: 250))
        desktop.close(1)

        // When
        let refused = await #expect(throws: CallError.self) { try await desktop.forgetFramesOf("mod-a") }

        // Then
        #expect(refused != nil && desktop.keepsFramesOf("mod-a"), "the desktop goes on with what it was not let keep")
    }

    @Test("the spaces are kept in the shell's state and stand on the next run, a seat in one not kept in the first",
          .timeLimit(.minutes(1)))
    func spacesAcrossRuns() async throws {
        // Given
        let spaces = home.appending(path: "state/shell/spaces.json")
        let (first, _) = try await run()
        first.addSpace("Work")
        first.renameSpace("1", "Home")
        try await until { (try? String(contentsOf: spaces, encoding: .utf8))?.contains("Home") == true }
        #expect(try Self.read(spaces)["made"] == .number(2), "how many ids were made is kept")
        try Data(#"{"made":3,"spaces":[{"id":"3","name":"Play"},{"id":"2","name":"Work"}]}"#.utf8).write(to: spaces)

        // When
        let (second, _) = try await run()
        open(second, 1, mod: "mod-a")
        let id = second.addSpace("Next")

        // Then
        let now = second.spacesNow().spaces
        #expect(now.map(\.name) == ["Play", "Work", "Next"], "the spaces kept, in their order")
        #expect(id == "4", "an id never made before")
        #expect(now[0].seats == [Desktop.local] && now[0].windows.map(\.id) == [1], "in the first space kept")
    }

    // MARK: - Private
    // A run: a core over the home, its shell's state read, and a desktop on it.
    private func run() async throws -> (Desktop, Core) {
        let core = Core()
        _ = try await core.initialize(
            home: home,
            ship: [],
            sources: [],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        let state = KeptState(folder: "shell")
        try await state.load(from: core, log: Log(folder: home.appending(path: "log"), name: "test"))
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: state
        )

        return (desktop, core)
    }

    private func open(_ desktop: Desktop, _ id: Int, mod: String) {
        desktop.open(
            id,
            mod: mod,
            name: "main",
            page: nil,
            size: Size(width: 300, height: 200),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "",
            activates: true
        )
    }

    private func until(_ done: () -> Bool) async throws {
        while !done() { try await Task.sleep(for: .milliseconds(20)) }
    }

    private static func read(_ file: URL) throws -> JSONValue {
        try JSONValue(data: Data(contentsOf: file))
    }

    private static func frame(
        _ level: String, _ x: Double, _ y: Double, _ width: Double, _ height: Double
    ) -> JSONValue {
        .object([
            "level": .string(level),
            "x": .number(x),
            "y": .number(y),
            "width": .number(width),
            "height": .number(height)
        ])
    }
}
