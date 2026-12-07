//
//  ConnectionTests.swift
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

// Connections, events, records, contributions and requests between pages that stand in for the mods' on the real core:
// `a`, a system mod granted deckit.reach-mods and providing `x/api`, and `b`, granted nothing, contributing to
// `x/api`, with its exports for those that reach it by id opened in lifecycle 0, both running, each lifecycle 0 of
// their runs begun.
@MainActor
@Suite("Connections, events and records", .serialized)
final class ConnectionTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "connection-tests-\(UUID().uuidString)")
    private let core = Core()
    private let identity = Identity()
    private let maker = FakeMaker()
    // What answers the pages, held for the test.
    private var services: [AnyObject] = []
    private let requests = Requests()
    // Each request told, as `from>to`.
    private var told: [String] = []

    // MARK: - Test
    @Test("a reach by id connects the mods, a call across it is answered by the other end, and its release ends it")
    func reachCallRelease() async throws {
        // Given
        let (a, b) = try await started()
        var asked: [JSONValue] = []
        maker.answer = { id, question in
            guard id == "b" else { return nil }
            asked.append(question)
            switch question.members?["channel"]?.text {
            case "deckit-shell:connection-connect":
                return ["value": .object(["value": .object(["ping": .bool(true)]), "references": .array([])])]

            case "deckit-shell:connection-called":
                return ["value": .object(["value": .object(["pong": .number(1)]), "references": .array([])])]

            default:
                return nil
            }
        }

        // When
        let reached = await a.ask("deckit-shell:connection-reach", reach("b"))
        let connected = try await told(a, "deckit-shell:connection-connected")
        let id = try #require(connected.first?.members?["id"])
        let called = await a.ask("deckit-shell:connection-call", .object([
            "run": .number(1),
            "connection": id,
            "number": .number(1),
            "args": .object(["value": .array([.number(1)]), "references": .array([])])
        ]))
        let released = await a.ask("deckit-shell:connection-release-reach", reach("b"))
        let ends = try await told(b, "deckit-shell:connection-disconnected")
            + told(a, "deckit-shell:connection-disconnected")
        let after = await a.ask("deckit-shell:connection-call", .object([
            "run": .number(1),
            "connection": id,
            "number": .number(1),
            "args": .object(["value": .array([]), "references": .array([])])
        ]))

        // Then
        #expect(reached == .object(["value": .null]))
        #expect(connected == [.object([
            "id": id,
            "name": .string("b"),
            "exports": .object(["value": .object(["ping": .bool(true)]), "references": .array([])]),
            "lifecycle": .number(0)
        ])])
        let question = try #require(asked.first?.members?["payload"]?.members)
        #expect(question["mod"] == .object(["name": .string("a")]))
        #expect(question["credential"]?.members?["mod"] == .string("a"))
        #expect(question["lifecycle"] == .number(0))
        #expect(called == .object([
            "value": .object(["value": .object(["pong": .number(1)]), "references": .array([])])
        ]))
        #expect(asked.last?.members?["payload"]?.members?["number"] == .number(1))
        #expect(released == .object(["value": .null]))
        #expect(ends == [.object(["id": id]), .object(["id": id])])
        #expect(after.members?["error"]?.members?["kind"] == .string("ENDED"))
        #expect(told == ["a>b", "a>b"])
    }

    @Test("what mods contribute to an interface is handed its owner, each entry with its mod, and no other mod")
    func contributions() async throws {
        // Given
        let (a, b) = try await started()

        // When
        let owned = await a.ask("deckit-shell:contributions", .object(["interface": .string("x/api")]))
        let notOwned = await b.ask("deckit-shell:contributions", .object(["interface": .string("x/api")]))

        // Then
        #expect(owned == .object(["value": .array([.object([
            "mod": .object(["name": .string("b")]),
            "credential": .object(["mod": .string("b"), "permissions": .array([])]),
            "entry": .object(["title": .string("B")])
        ])])]))
        #expect(notOwned.members?["error"]?.members?["kind"] == .string("NOT_OWNER"))
    }

    @Test("a reach the core or the guard refuses is answered with its kind")
    func reachRefused() async throws {
        // Given
        let (a, b) = try await started()

        // When
        let own = await a.ask("deckit-shell:connection-reach", reach("a"))
        let unpermitted = await b.ask("deckit-shell:connection-reach", reach("a"))

        // Then
        #expect(own.members?["error"]?.members?["kind"] == .string("INVALID_ARGUMENT"))
        #expect(unpermitted.members?["error"]?.members?["kind"] == .string("NOT_PERMITTED"))
    }

    @Test("a connection its service refuses is told its client as a refusal at call, a kind kept, any other REFUSED")
    func serviceRefuses() async throws {
        // Given
        let (a, _) = try await started()
        var kind: JSONValue = .string("BUSY")
        maker.answer = { id, question in
            guard id == "b", question.members?["channel"] == .string("deckit-shell:connection-connect") else {
                return nil
            }
            return ["error": .object(["message": .string("busy"), "kind": kind])]
        }

        // When
        _ = await a.ask("deckit-shell:connection-reach", reach("b"))
        let first = try await told(a, "deckit-shell:connection-connected")
        _ = await a.ask("deckit-shell:connection-release-reach", reach("b"))
        kind = .string("busy")
        _ = await a.ask("deckit-shell:connection-reach", reach("b"))
        let both = try await told(a, "deckit-shell:connection-connected", count: 2)

        // Then
        let refusal = try #require(first.first?.members?["refusal"])
        #expect(refusal == .object([
            "stage": .string("call"),
            "kind": .string("BUSY"),
            "message": .string("b did not connect: busy")
        ]))
        #expect(first.first?.members?["exports"] == nil)
        #expect(both.last?.members?["refusal"]?.members?["kind"] == .string("REFUSED"))
    }

    @Test("a lifecycle that reaches an id no mod is listed under is told the refusal on its page")
    func reachUnlaunched() async throws {
        // Given
        let (a, _) = try await started()

        // When
        let reached = await a.ask("deckit-shell:connection-reach", reach("nope"))
        let unreached = try await told(a, "deckit-shell:connection-unreached")

        // Then
        #expect(reached == .object(["value": .null]))
        let told = try #require(unreached.first?.members)
        #expect(told["lifecycle"] == .number(0))
        #expect(told["name"] == .string("nope"))
        #expect(told["refusal"] == .object([
            "stage": .string("call"),
            "kind": .string("NOT_INSTALLED"),
            "message": .string("no mod is listed under nope")
        ]))
    }

    @Test("an event a run sends reaches the pages of the runs that listen to it, with what it carries")
    func eventDelivered() async throws {
        // Given
        let (a, b) = try await started()
        a.tell("deckit-shell:event-listen", .object(["run": .number(1), "names": .array([.string("b:ready")])]))
        try await Task.sleep(for: .milliseconds(100))

        // When
        let sent = await b.ask("deckit-shell:event-emit", .object([
            "run": .number(1),
            "name": .string("ready"),
            "args": .array([.string("launching")])
        ]), sync: true)
        let heard = try await told(a, "deckit-shell:event")

        // Then
        #expect(sent == .object(["value": .bool(true)]))
        #expect(heard == [.object(["name": .string("b:ready"), "args": .array([.string("launching")])])])
        #expect(messages(b, "deckit-shell:event").isEmpty)
    }

    @Test("a mod's records are its own: written, read back, listed and removed")
    func records() async throws {
        // Given
        let (a, b) = try await started()
        let value: JSONValue = .object(["x": .array([.number(1), .string("two")])])

        // When
        let written = await a.ask("deckit-shell:record-write", .object(["key": .string("k"), "value": value]))
        let read = await a.ask("deckit-shell:record-read", .object(["key": .string("k")]), sync: true)
        let other = await b.ask("deckit-shell:record-read", .object(["key": .string("k")]), sync: true)
        let keys = await a.ask("deckit-shell:record-keys", sync: true)
        _ = await a.ask("deckit-shell:record-remove", .object(["key": .string("k")]))
        let removed = await a.ask("deckit-shell:record-read", .object(["key": .string("k")]), sync: true)

        // Then
        #expect(written == .object(["value": .bool(true)]))
        #expect(read == .object(["value": value]))
        #expect(other == .object(["value": .null]))
        #expect(keys == .object(["value": .array([.string("k")])]))
        #expect(removed == .object(["value": .null]))
    }

    // MARK: - Private
    // `a` and `b` launched, the services bound, each run's lifecycle 0 begun.
    private func started() async throws -> (FakePage, FakePage) {
        let sources = root.appending(path: "source")
        let provider = "[permissions]\n\"deckit.reach-mods\" = \"Reaches.\"\n[interfaces]\nprovides = { \"x/api\" = [1] }\n"
        for (id, permissions) in [("a", provider), ("b", "[[contributes.\"x/api\"]]\ntitle = \"B\"\n")] {
            let folder = sources.appending(path: id)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let manifest = "id = \"\(id)\"\nversion = \"1.0.0\"\napi = \"1.0.0\"\nmain = \"main.js\"\n\(permissions)"
            try Data(manifest.utf8).write(to: folder.appending(path: "manifest.toml"))
            try Data("// \(id)".utf8).write(to: folder.appending(path: "main.js"))
        }
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [
                ShippedMod(folder: sources.appending(path: "a"), system: true),
                ShippedMod(folder: sources.appending(path: "b"), system: false)
            ],
            sources: [],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        _ = try await core.installShipped()
        _ = try await core.readCatalog()
        maker.exportedIn["b"] = ["b": 0]
        let log = Log(folder: root.appending(path: "logs"), name: "test")
        let passage = Passage(identity: identity, log: log)
        let runner = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker,
            timeout: RunTimeout(launch: 20, end: 5),
            log: log
        )
        services = [
            Connections(core: core, passage: passage, identity: identity, runner: runner, requests: requests),
            Contributions(core: core, passage: passage, identity: identity),
            Events(core: core, passage: passage, identity: identity, runner: runner, log: log),
            Records(core: core, passage: passage, identity: identity),
            runner
        ]
        _ = requests.onRequest { [weak self] request in self?.told.append("\(request.from)>\(request.to)") }
        try await runner.launch("a")
        try await runner.launch("b")
        let a = try #require(maker.pages["a"]?.last)
        let b = try #require(maker.pages["b"]?.last)
        for page in [a, b] {
            let lifecycle: JSONValue = .object(["run": .number(1), "lifecycle": .number(0)])
            let begun = await page.ask("deckit-shell:connection-begin", lifecycle)
            #expect(begun == .object(["value": .array([])]))
        }

        return (a, b)
    }

    private func reach(_ target: String) -> JSONValue {
        .object(["run": .number(1), "lifecycle": .number(0), "target": .string(target)])
    }

    private func messages(_ page: FakePage, _ channel: String) -> [JSONValue] {
        page.messages.filter { message in message.members?["channel"] == .string(channel) }
            .map { message in message.members?["payload"] ?? .null }
    }

    // What the page was told on `channel`, once it was told it `count` times.
    private func told(_ page: FakePage, _ channel: String, count: Int = 1) async throws -> [JSONValue] {
        for _ in 0..<200 where messages(page, channel).count < count {
            try await Task.sleep(for: .milliseconds(10))
        }
        return messages(page, channel)
    }
}
