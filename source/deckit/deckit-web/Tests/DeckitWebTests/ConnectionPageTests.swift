//
//  ConnectionPageTests.swift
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

// The two script mods of a conformance case, mod-a granted deckit.reach-mods and mod-b with exports for those that
// reach it by id, launched through the core and the runner on their pages, booted with page.js (deckit build writes it
// into .build/) and the conformance host's layer stacked over deckit, as `deckit conformance` stacks it, in a window
// off screen that is never shown: the test makes each call through that layer as a step of the case does.
@MainActor
@Suite(.serialized)
struct ConnectionPageTests {
    // MARK: - Property
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let mods = root.appendingPathComponent(
        "spec/DECKIT-11/conformance/a-function-in-the-exports-is-called-across-the-connection/mods"
    )
    private static let call = channel("conformance/call")
    private static let heard = channel("conformance/heard")

    // MARK: - Test
    @Test(
        "a mod reaches another by its id, a call across the connection is answered, and an event is delivered",
        .timeLimit(.minutes(1))
    )
    func connectionAcrossPages() async throws {
        // Given
        let key = UUID().uuidString

        // When
        let (reached, pinged, listened, emitted, heard) = try await run(key: key)

        // Then
        #expect(reached == .object(["answers": .object([:])]))
        #expect(pinged == .object(["answers": .object(["pong": .number(1)])]))
        #expect(listened == .object([:]))
        #expect(emitted == .object([:]))
        #expect(heard == .object(["answers": .array([.array([.string("launching")])])]))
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
    // Runs the case and answers what mod-a was answered (the reach, the call, the listen), what mod-b's emit was
    // answered, and what mod-a heard.
    private func run(key: String) async throws -> (JSONValue, JSONValue, JSONValue, JSONValue, JSONValue) {
        let home = FileManager.default.temporaryDirectory.appending(path: "connection-page-tests-\(UUID().uuidString)")
        let core = Core()
        let result = try await core.initialize(
            home: home.appending(path: "home", directoryHint: .isDirectory),
            ship: [
                ShippedMod(folder: Self.mods.appendingPathComponent("mod-a"), system: true),
                ShippedMod(folder: Self.mods.appendingPathComponent("mod-b"), system: false)
            ],
            sources: [],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        _ = try await core.installShipped()
        _ = try await core.readCatalog()
        let log = Log(folder: home.appending(path: "logs"), name: "test")
        let identity = Identity()
        let passage = Passage(identity: identity, log: log)
        passage.declare([Self.call, Self.heard])
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "conformance"))
        let maker = Maker(key: key, script: try Self.script())
        let runner = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker,
            timeout: result.timeout,
            log: log
        )
        let services: [AnyObject] = [
            Connections(core: core, passage: passage, identity: identity, runner: runner, requests: Requests()),
            Events(core: core, passage: passage, identity: identity, runner: runner, log: log),
            Records(core: core, passage: passage, identity: identity)
        ]
        try await runner.launch("mod-a")
        let a = try #require(identity.page(of: "mod-a"))

        let reached = try await passage.ask(a, on: Self.call, step(2, "dependencies.reach", [.string("mod-b")]))
        let b = try #require(identity.page(of: "mod-b"))
        let pinged = try await passage.ask(a, on: Self.call, step(3, "ping", [.number(1)], of: 2))
        let listen = step(4, "events.on", [.string("mod-b:ready")], listener: true)
        let listened = try await passage.ask(a, on: Self.call, listen)
        let emit = step(5, "events.emit", [.string("ready"), .string("launching")])
        let emitted = try await passage.ask(b, on: Self.call, emit)
        var heard: JSONValue = .null
        for _ in 0..<100 {
            heard = try await passage.ask(a, on: Self.heard)
            guard heard == .object(["answers": .array([])]) else { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        try await runner.unload(["mod-a", "mod-b"])
        _ = (setup, services)
        maker.close()

        return (reached, pinged, listened, emitted, heard)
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

    // A channel to the conformance host's layer that asks it and is answered.
    private static func channel(_ name: String) -> Channel {
        Channel(name: name, to: .page, fields: [], reply: true, sync: false, guard: nil)
    }

    // A call of the case's, the `number`th step: `member` of the handle deckit, or of what step `of` answered.
    private func step(
        _ number: Int,
        _ member: String,
        _ args: [JSONValue],
        of: Int? = nil,
        listener: Bool = false
    ) -> JSONValue {
        .object([
            "step": .number(Double(number)),
            "member": .string(member),
            "args": .array(args),
            "of": of.map { of in .number(Double(of)) } ?? .null,
            "listener": .bool(listener)
        ])
    }
}
