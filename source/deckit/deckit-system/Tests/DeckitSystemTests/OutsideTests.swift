//
//  OutsideTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import CryptoKit
import Foundation
import Testing
import Deck
import Deckit
import DeckitWire
@testable import DeckitSystem

// The outside over the real core and the fake transport, from cli/test/outside-wire.js and cli/test/socket.js: a party
// arrives, initializes, and proves it is `fable` by a key the test signs with; what it asks then is held to its
// method's fields, and the run it hosts is asked and told as a page's is.
@MainActor
@Suite("Outside", .serialized)
final class OutsideTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "outside-tests-\(UUID().uuidString)")
    private let privateKey = Curve25519.Signing.PrivateKey()
    private let core = Core()
    private let identity = Identity()
    private let transport = FakeTransport()
    private let log: Log
    private let passage: Passage
    private let runner: Runner
    private let seats: Seats
    private let records: Records
    private let events: Events
    private let sut: Outside
    private var asked = 0

    init() {
        log = Log(folder: root.appending(path: "logs"), name: "test")
        passage = Passage(identity: identity, log: log)
        runner = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: FakeMaker(),
            timeout: RunTimeout(launch: 20, end: 5),
            log: log
        )
        seats = Seats(
            core: core,
            passage: passage,
            identity: identity,
            runner: runner,
            machine: FakeSitting(),
            kept: .standard,
            name: "Host",
            log: log
        )
        records = Records(core: core, passage: passage, identity: identity)
        events = Events(core: core, passage: passage, identity: identity, runner: runner, log: log)
        sut = Outside(
            core: core,
            passage: passage,
            runner: runner,
            seats: seats,
            transport: transport,
            path: root.appending(path: "deckit.sock").path,
            log: log
        )
    }

    // MARK: - Test
    @Test("a party that proves its key is bound: its principal, run, permissions, end and seat, the limit raised")
    func bound() async throws {
        // Given
        let party = try await started()

        // When
        let answer = try await authenticate(party)

        // Then
        let result = try #require(answer.members?["result"]?.members)
        #expect(transport.listened.map(\.limit) == [4096])
        #expect(result["principal"] == .string("fable") && result["end"] == .number(5))
        #expect(result["run"]?.number != nil)
        #expect(result["permissions"]?.items?.contains(.string("deckit.seat")) == true)
        #expect(result["seat"]?.members?["user"]?.members?["id"] == .string("fable"))
        #expect(party.limits == [4096, 1_048_576] && !party.closed)
    }

    @Test("initialize once and first, of protocol 1, a method only after authenticate, and none it does not know")
    func order() async throws {
        // Given
        let party = try await started()

        // When
        let early = await ask(party, "record/keys")
        let unknown = await ask(transport.arrive(), "initialize", .object(["protocol": .number(2)]))
        _ = try await authenticate(party)
        let twice = await ask(party, "initialize", .object(["protocol": .number(1)]))
        let none = await ask(party, "record/drop")

        // Then
        #expect(code(early) == -32002 && message(early) == "record/keys before authenticate")
        #expect(code(unknown) == -32600 && message(unknown) == "protocol 1 is spoken")
        #expect(code(twice) == -32600 && message(twice) == "a transport connection is initialized once")
        #expect(code(none) == -32601 && message(none) == "no method record/drop")
        #expect(!party.closed)
    }

    @Test("a proof the core refuses is one refusal, and the transport connection closes")
    func refused() async throws {
        // Given
        let party = try await started()

        // When
        let answer = try await authenticate(party, signedBy: Curve25519.Signing.PrivateKey())

        // Then
        #expect(code(answer) == -32803 && answer.members?["error"]?.members?["data"] != nil)
        #expect(party.closed)
    }

    @Test("a line that is not a JSON object closes the transport connection")
    func malformedLine() async throws {
        // Given
        let party = try await started()
        let other = transport.arrive()

        // When
        party.receive("{ not json")
        other.receive("[1]")

        // Then
        #expect(party.closed && other.closed)
    }

    @Test("a method that is not its fields is a bad argument, said under the method's name")
    func malformed() async throws {
        // Given
        let party = try await started()
        _ = try await authenticate(party)
        let cases: [(String, JSONValue, String)] = [
            ("seat/read", .object([:]), "seat/read needs of"),
            ("seat/input", .object(["event": .string("key")]), "seat/input needs type"),
            ("seat/watch", .object(["of": .string("changes")]), "seat/watch needs on"),
            ("seat/watch", .object(["of": .string("changes"), "on": .number(1)]),
             "seat/watch's on is number, not boolean"),
            ("record/read", .object([:]), "record/read needs key"),
            ("record/read", .object(["key": .number(5)]), "record/read's key is number, not string"),
            ("record/keys", .object(["other": .number(1)]), "record/keys has no field other"),
            ("connection/reach", .object(["lifecycle": .number(0)]), "connection/reach needs target"),
            ("runner/started", .object([:]), "runner/started needs contributions"),
            ("runner/problem", .object(["problem": .number(5)]), "runner/problem's problem is number, not string"),
            ("connection/end", .object(["lifecycle": .number(0), "other": .number(1)]),
             "connection/end has no field other"),
            ("connection/let-go", .object(["connection": .number(1), "number": .number(0)]),
             "connection/let-go needs count"),
            ("event/listen", .object(["names": .string("ada:ping")]), "event/listen's names is string, not array"),
            ("event/emit", .object(["name": .string("ping")]), "event/emit needs args"),
            ("connection/end", .object(["lifecycle": .number(0), "run": .number(1)]),
             "connection/end has no field run"),
            ("runner/started", .object(["contributions": .object([:]), "summary": .object([:])]),
             "runner/started has no field summary"),
            ("connection/begin", .object(["lifecycle": .number(0.5)]),
             "connection/begin's lifecycle is number, not integer"),
            ("connection/call", .object(["connection": .number(1.5), "number": .number(0), "args": .object([:])]),
             "connection/call's connection is number, not integer"),
            ("connection/call", .object(["connection": .number(1), "number": .number(1e30), "args": .object([:])]),
             "connection/call's number is number, not integer"),
            ("connection/let-go", .object(["connection": .number(1), "number": .number(0), "count": .number(2.5)]),
             "connection/let-go's count is number, not integer"),
            ("record/keys", .string("all"), "record/keys carries an object, not string"),
            ("runner/quit", .array([]), "runner/quit carries an object, not array"),
            ("record/keys", .null, "record/keys carries an object, not null")
        ]

        // When
        var answers: [JSONValue] = []
        for (method, params, _) in cases { answers.append(await ask(party, method, params)) }

        // Then
        for ((method, params, expected), answer) in zip(cases, answers) {
            let data = answer.members?["error"]?.members?["data"]?.members
            #expect(
                data?["kind"] == .string("INVALID_ARGUMENT") && data?["stage"] == .string("call")
                    && message(answer) == expected,
                "\(method) \(params): \(answer)"
            )
        }
        #expect(cases.count == 23)
    }

    @Test("what is well formed reaches what answers or hears it, as the run the connection hosts")
    func passing() async throws {
        // Given
        let party = try await started()
        _ = try await authenticate(party)

        // When
        let keys = await ask(party, "record/keys")
        let read = await ask(party, "record/read", .object(["key": .string("note")]))
        let told = await ask(party, "event/listen", .object(["names": .array([.string("fable:ping")])]))
        let run = try #require(runner.runOf("fable")?.number)
        var heard: [String] = []
        try await until {
            heard = (try? await self.core.emit("ping", from: "fable", run: run).listeners) ?? []
            return !heard.isEmpty
        }

        // Then
        #expect(keys.members?["error"] == nil && keys.members?["result"] != nil, "\(keys)")
        #expect(read.members?["error"] == nil && read.members?["result"] == .null, "\(read)")
        #expect(told.members?["error"] == nil && told.members?["result"] == .bool(true), "\(told)")
        #expect(heard == ["fable"])
    }

    @Test("runner/stop is asked of the party, and its answer ends the run")
    func stop() async throws {
        // Given
        let party = try await started()
        _ = try await authenticate(party)
        _ = await ask(party, "runner/started", .object(["contributions": .object([:])]))
        try await until { self.runner.runOf("fable")?.state == .running }
        var stops = 0
        party.heard = { message in
            guard message.members?["method"] == .string("runner/stop"), let id = message.members?["id"] else { return }
            stops += 1
            Task { @MainActor in self.send(party, ["id": id, "result": .string("stopping")]) }
        }

        // When
        try await runner.unload(["fable"])

        // Then
        #expect(stops == 1)
        #expect(runner.runOf("fable")?.state ?? .notRunning == .notRunning)
    }

    @Test("an output the user's seat watches is told the party as a notification")
    func output() async throws {
        // Given
        let teller = try seats.serve(tells: ["changes": SeatTell(fields: [], on: true)])
        let party = try await started()
        _ = try await authenticate(party)
        let seat = try #require(seats.list().first { seat in seat.user.id == "fable" })

        // When
        try teller.tell(seat, of: "changes")

        // Then
        let told = party.sent.last?.members
        #expect(told?["method"] == .string("seat/output") && told?["id"] == nil)
        #expect(told?["params"] == .object(["of": .string("changes")]))
    }

    @Test("the party's leave ends its run once, and its user's seat closes")
    func leave() async throws {
        // Given
        let party = try await started()
        _ = try await authenticate(party)
        var closed: [String] = []
        _ = seats.onClose { seat in closed.append(seat.user.id) }
        var ended: [String?] = []
        runner.onOutside { run in if run.state == .notRunning { ended.append(run.problem) } }

        // When
        party.leave()
        try await until { !ended.isEmpty }

        // Then
        #expect(ended == ["its transport connection closed"])
        #expect(closed == ["fable"])
    }

    // MARK: - Private
    // The core started with `fable` kept, its key the test's, and a party arrived and initialized.
    private func started() async throws -> FakeConnection {
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [],
            sources: [],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        await seats.start()
        try await core.addUser(User(id: "fable", name: "Fable"))
        let key = AuthorizedKey(scheme: .ed25519, key: privateKey.publicKey.rawRepresentation, name: "test")
        try await core.addKey(key, to: "fable")
        sut.start()

        return transport.arrive()
    }

    // `party` initializes, if it has not, and proves it is `fable` by a signature of `signer`'s.
    private func authenticate(
        _ party: FakeConnection,
        signedBy signer: Curve25519.Signing.PrivateKey? = nil
    ) async throws -> JSONValue {
        let nonce = Data(repeating: 7, count: 32)
        let initialized = await ask(
            party,
            "initialize",
            .object(["protocol": .number(1), "nonce": .string(nonce.base64EncodedString())])
        )
        let challenge = initialized.members?["result"]?.members?["challenge"]?.text ?? ""
        let transcript = Data("deckit-authenticate-1".utf8) + [0] + Data("fable".utf8) + [0]
            + (Data(base64Encoded: challenge) ?? Data()) + nonce
        let signature = try (signer ?? privateKey).signature(for: transcript)

        return await ask(party, "authenticate", .object([
            "principal": .string("fable"),
            "scheme": .string("ed25519"),
            "key": .string(privateKey.publicKey.rawRepresentation.base64EncodedString()),
            "signature": .string(signature.base64EncodedString())
        ]))
    }

    // What `party` is answered to `method`, sent as a request of its own id; `params` left out for nil.
    private func ask(_ party: FakeConnection, _ method: String, _ params: JSONValue? = nil) async -> JSONValue {
        asked += 1
        let id = JSONValue.number(Double(asked))
        var request: [JSONName: JSONValue] = ["jsonrpc": .string("2.0"), "id": id, "method": .string(method)]
        if let params { request["params"] = params }
        let line = String(decoding: (try? JSONEncoder().encode(JSONValue.object(request))) ?? Data(), as: UTF8.self)

        return await withCheckedContinuation { continuation in
            party.heard = { message in
                guard message.members?["id"] == id, message.members?["method"] == nil else { return }
                continuation.resume(returning: message)
            }
            party.receive(line)
        }
    }

    // `party` sends `message`, as JSON-RPC 2.0.
    private func send(_ party: FakeConnection, _ message: [JSONName: JSONValue]) {
        var message = message
        message["jsonrpc"] = .string("2.0")
        party.receive(String(decoding: (try? JSONEncoder().encode(JSONValue.object(message))) ?? Data(), as: UTF8.self))
    }

    // Returns once `done()`, or after 5 seconds.
    private func until(_ done: () async -> Bool) async throws {
        for _ in 0..<500 {
            if await done() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private func code(_ answer: JSONValue) -> Double? {
        answer.members?["error"]?.members?["code"]?.number
    }

    private func message(_ answer: JSONValue) -> String? {
        answer.members?["error"]?.members?["message"]?.text
    }
}
