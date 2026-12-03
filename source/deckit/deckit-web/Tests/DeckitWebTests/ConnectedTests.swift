//
//  ConnectedTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import Foundation
import Testing
import Deck
import Deckit
import DeckitWire
import DeckitSystem
@testable import DeckitWeb

// Deckit connected over a fake machine seam, shipping the two script mods of a conformance case, mod-a granted
// deckit.reach-mods and mod-b with exports for those that reach it by id, with the conformance host's layer stacked:
// mod-a is launched through what connect answers, and the test makes each call through that layer as a step of the
// case does, then quits deckit.
@MainActor
@Suite(.serialized)
struct ConnectedTests {
    // MARK: - Property
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let mods = root.appendingPathComponent(
        "spec/DECKIT-11/conformance/a-function-in-the-exports-is-called-across-the-connection/mods"
    )
    private static let call = Channel(name: "conformance/call", to: .page, fields: [], reply: true, sync: false,
                                      guard: nil)

    // MARK: - Test
    @Test("a mod launched through what connect answers reaches another and calls it, and quit ends both runs",
          .timeLimit(.minutes(1)))
    func connectAndQuit() async throws {
        // Given
        let key = UUID().uuidString
        let folder = FileManager.default.temporaryDirectory.appending(path: "connected-tests-\(UUID().uuidString)")

        // When
        let (listed, listened, reached, pinged, running, left) = try await run(key: key, folder: folder)

        // Then
        #expect(listed == ["mod-a", "mod-b"])
        #expect(listened == [folder.appending(path: "home/deckit.sock").path(percentEncoded: false)])
        #expect(reached == .object(["answers": .object([:])]))
        #expect(pinged == .object(["answers": .object(["pong": .number(1)])]))
        #expect(running == ["mod-a", "mod-b"])
        #expect(left.isEmpty)
        // The pages closed and let go, their stores are removed, once WebKit has let go of them too, a moment after.
        for id in ["mod-a", "mod-b"] {
            let store = ModPage.store(key: key, name: "deckit:test:deckit://\(id).mod")
            for attempt in 1... {
                do {
                    try await ModPage.remove(store: store)
                    break
                } catch where attempt < 40 {
                    try await Task.sleep(for: .milliseconds(50))
                }
            }
        }
    }

    // MARK: - Private
    // Runs the case and answers the mods listed, the addresses listened on, what mod-a was answered (the reach, the
    // call), the mods that ran, and those whose run has not ended at quit or whose page is still the one it ran on.
    private func run(
        key: String,
        folder: URL
    ) async throws -> ([String], [String], JSONValue, JSONValue, [String], [String]) {
        let seam = FakeSeam()
        let maker = Maker(key: key, script: try Self.script())
        let sut = Connected.connect(
            machine: Connected.Machine(
                clipboard: seam,
                notifications: seam,
                opening: seam,
                app: seam,
                sitting: seam,
                transport: seam,
                dialogs: seam,
                keeping: seam,
                maker: maker
            ),
            config: Connected.Config(api: try #require(Version("1.0.0")), key: key, version: "0.0.0", source: "test"),
            folders: Connected.Folders(
                home: folder.appending(path: "home", directoryHint: .isDirectory),
                user: folder.appending(path: "user", directoryHint: .isDirectory),
                ship: [
                    ShippedMod(folder: Self.mods.appendingPathComponent("mod-a"), system: true),
                    ShippedMod(folder: Self.mods.appendingPathComponent("mod-b"), system: false)
                ],
                downloads: folder.appending(path: "downloads", directoryHint: .isDirectory)
            ),
            layers: [Layer(name: "conformance")]
        )

        try await sut.whenStarted()
        let listed = try await sut.list().map(\.manifest.id).sorted()
        try await sut.launch("mod-a")
        let a = try #require(try await sut.runs().first { run in run.run.mod == "mod-a" }?.page)
        let reached = try await sut.channels.ask(a, on: Self.call, step(2, "dependencies.reach", [.string("mod-b")]))
        let pinged = try await sut.channels.ask(a, on: Self.call, step(3, "ping", [.number(1)], of: 2))
        let ran = try await sut.runs()
        await sut.quit()
        // An ended run's page is closed and a new one, not loaded, takes its place for the mod's next launch.
        let left = try await sut.runs().filter { run in
            run.run.state != .notRunning || ran.contains { old in old.run.mod == run.run.mod && old.page === run.page }
        }
        maker.close()

        return (listed, seam.listened, reached, pinged, ran.map(\.run.mod).sorted(), left.map(\.run.mod))
    }

    // page.js with the conformance host's layer stacked over deckit, as `deckit conformance` assembles its preload.
    private static func script() throws -> String {
        let page = try String(contentsOf: root.appendingPathComponent(".build/page.js"), encoding: .utf8)
        let layer = try String(
            contentsOf: root.appendingPathComponent("source/cli/conformance/page.js"),
            encoding: .utf8
        )
        let boot = "const environment = DeckitRenderer.boot"
        let layers = "{ layers: DeckitRenderer.LAYERS }"
        guard page.contains(boot), page.contains(layers) else { throw CallError("page.js boots in another way") }

        return page
            .replacingOccurrences(of: boot, with: "\(layer)\n;\n\(boot)")
            .replacingOccurrences(
                of: layers,
                with: "{ layers: { ...DeckitRenderer.LAYERS, conformance: conformanceLayer } }"
            )
    }

    // A call of the case's, the `number`th step: `member` of the handle deckit, or of what step `of` answered.
    private func step(_ number: Int, _ member: String, _ args: [JSONValue], of: Int? = nil) -> JSONValue {
        .object([
            "step": .number(Double(number)),
            "member": .string(member),
            "args": .array(args),
            "of": of.map { of in .number(Double(of)) } ?? .null,
            "listener": .bool(false)
        ])
    }
}
