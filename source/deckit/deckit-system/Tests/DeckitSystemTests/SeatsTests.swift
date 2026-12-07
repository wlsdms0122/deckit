//
//  SeatsTests.swift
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

// The seats over the real core, from cli/test/seats.js: the local user kept and seated as it starts, the user `fable`
// admitted by a proof signed with the test's key, at once or after whoever is at the machine (the test's) answered,
// and the seat's channels asked by its page, `fable`'s, granted the seat permission; page `m` runs a mod granted
// none.
@MainActor
@Suite("Seats", .serialized)
final class SeatsTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "seats-tests-\(UUID().uuidString)")
    private let privateKey = Curve25519.Signing.PrivateKey()
    private let core = Core()
    private let identity = Identity()
    private let machine = FakeSitting()
    private let guest = FakePage()
    private let mod = FakePage()
    private let log: Log
    private let passage: Passage
    private let runner: Runner
    private let sut: Seats
    private var transports = 0
    // What the served input was handed, as `seat event`.
    private var handed: [String] = []
    // The shell's outputs: `changes` told a seat once it watches, `clipboard` from the moment it opens.
    private let tells = [
        "changes": SeatTell(fields: [Field("mark", .integer)], on: false),
        "clipboard": SeatTell(fields: [Field("text", .string)], on: true)
    ]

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
        sut = Seats(
            core: core,
            passage: passage,
            identity: identity,
            runner: runner,
            machine: machine,
            kept: .standard,
            name: "Host",
            log: log
        )
        identity.add(guest, mod: PageMod(id: "fable", granted: ["deckit.seat"]))
        identity.add(mod, mod: PageMod(id: "m", granted: []))
        for page in [guest, mod] { page.listener = passage }
    }

    // MARK: - Test
    @Test("the local user is kept under the host's name and sits at the local seat, not idle once it opened")
    func local() async throws {
        // Given
        try await started()

        // When
        let users = try await core.users()

        // Then
        #expect(users.contains(User(id: "local", name: "Host")))
        let local = try #require(sut.local)
        #expect(local.local && sut.list() == [local])
        #expect(try sut.isIdle(local) == false)
    }

    @Test("an admission that waits is told so and asks the machine: its no, a throw and a party that leaves refuse")
    func asking() async throws {
        // Given
        try await started()
        _ = try await sut.settings(asking: true)
        var told = 0

        // When
        machine.answer = { _ in false }
        let no = await refusal { try await self.admit(asking: { told += 1 }) }
        machine.answer = { _ in throw CallError("no box") }
        let thrown = await refusal { try await self.admit() }
        machine.answer = { _ in try await Task.sleep(for: .seconds(60)); return true }
        let left = await refusal { try await self.admit(whenEnds: { leave in Task { leave() } }) }
        machine.answer = { user in user.id == "fable" }
        let seated = try await admit()

        // Then
        #expect(told == 1)
        #expect(machine.asked == ["fable", "fable", "fable", "fable"])
        #expect(machine.cancelled == 1)
        #expect([no, thrown, left].allSatisfy { error in error?.kind == "REFUSED" })
        #expect(seated.seat.user.id == "fable" && !seated.seat.local)
        #expect(sut.list().map(\.user.id) == ["local", "fable"])
    }

    @Test("a user the core seats at once sits unasked, with a source of its own that says who to no one")
    func atOnce() async throws {
        // Given
        try await started()
        var opened: [String] = []
        sut.onOpen { seat in opened.append(seat.id) }

        // When
        let seated = try await admit(asking: { Issue.record("asked") })

        // Then
        let seat = seated.seat
        #expect(machine.asked.isEmpty && opened == [seat.id])
        #expect(seat.source.count > 8 && seat.source != sut.local?.source)
        #expect(![seat.id, seat.user.id].contains { word in seat.source.contains(word) })
    }

    @Test("a sender without the seat permission, and one with it at no seat, are refused")
    func refused() async throws {
        // Given
        try await started()
        try serve()

        // When
        let seatless = await guest.ask("deckit-shell:seat-input", pointer())
        let unpermitted = await mod.ask("deckit-shell:seat-read", .object(["of": .string("desktop")]))

        // Then
        #expect(kind(seatless) == "REFUSED" && kind(unpermitted) == "NOT_PERMITTED")
    }

    @Test("each answer is served once and each name named once")
    func servedOnce() async throws {
        // Given
        try serve()

        // Then
        #expect(throws: SeatsError.self) { try self.sut.serve(input: ({ _, _ in .null }, events: [:])) }
        #expect(throws: SeatsError.self) { try self.sut.serve(tells: ["clipboard": SeatTell(fields: [], on: true)]) }
    }

    @Test("what a seat does and reads is handed to what is served with the seat and its source, and answered so")
    func handed() async throws {
        // Given
        try await started()
        try serve()
        let seat = try await admit().seat

        // When
        let pressed = await guest.ask("deckit-shell:seat-input", pointer())
        let read = await guest.ask("deckit-shell:seat-read", .object(["of": .string("desktop")]))

        // Then
        #expect(pressed.members?["value"]?.members?["by"] == .string(seat.id))
        #expect(handed == ["\(seat.id) pointer down 4 \(seat.source)"])
        #expect(read.members?["value"] == .string("desktop for \(seat.id)"))
    }

    @Test("an event or read of no kind, of a type its kind has not, with fields not its own or not integers is refused")
    func invalid() async throws {
        // Given
        try await started()
        try serve()
        _ = try await admit()

        // When
        let inputs: [[JSONName: JSONValue]] = [
            ["event": .string("key"), "type": .string("down")],
            ["event": .string("key"), "type": .string("scroll"), "code": .string("KeyA"), "key": .string("a")],
            ["event": .string("act"), "type": .string("press")],
            ["event": .string("pointer"), "type": .string("down"), "source": .string("x")],
            ["event": .string("pointer"), "type": .string("down"), "button": .number(0.5)]
        ]
        let reads: [[JSONName: JSONValue]] = [
            ["of": .string("weather")],
            ["of": .string("clipboard")],
            ["of": .string("desktop"), "depth": .number(1.5)],
            ["of": .string("desktop"), "scale": .number(2)]
        ]
        var answers: [JSONValue] = []
        for input in inputs { answers.append(await guest.ask("deckit-shell:seat-input", .object(input))) }
        for read in reads { answers.append(await guest.ask("deckit-shell:seat-read", .object(read))) }
        let watch: JSONValue = .object(["of": .string("picture"), "on": .bool(true)])
        answers.append(await guest.ask("deckit-shell:seat-watch", watch))

        // Then
        #expect(answers.allSatisfy { answer in kind(answer) == "INVALID_ARGUMENT" })
        #expect(handed.isEmpty)
    }

    @Test("a seat is told an output while it watches it, one told from its opening from the attach on, by its name")
    func told() async throws {
        // Given
        try await started()
        let teller = try serve()
        let seat = try await admit().seat

        // When
        try teller.tell(seat, of: "changes", ["mark": .number(2)])
        try teller.tell(seat, of: "clipboard", ["text": .string("ab")])
        _ = await guest.ask("deckit-shell:seat-watch", .object(["of": .string("changes"), "on": .bool(true)]))
        try teller.tell(seat, of: "changes", ["mark": .number(3)])
        _ = await guest.ask("deckit-shell:seat-watch", .object(["of": .string("changes"), "on": .bool(false)]))
        _ = await guest.ask("deckit-shell:seat-watch", .object(["of": .string("clipboard"), "on": .bool(false)]))
        try teller.tell(seat, of: "changes", ["mark": .number(4)])
        try teller.tell(seat, of: "clipboard", ["text": .string("cd")])
        try teller.tell(try #require(sut.local), of: "clipboard", ["text": .string("ef")])

        // Then
        #expect(outputs() == [
            .object(["of": .string("clipboard"), "text": .string("ab")]),
            .object(["of": .string("changes"), "mark": .number(3)])
        ])
        #expect(throws: SeatsError.self) { try teller.tell(seat, of: "picture") }
        #expect(throws: SeatsError.self) { try teller.tell(seat, of: "changes") }
    }

    @Test("a seat closes as its user's run ends, and its sender sits at none; the settings set idle time")
    func closes() async throws {
        // Given
        try await started()
        try serve()
        let seat = try await admit().seat
        var closed: [String] = []
        sut.onClose { seat in closed.append(seat.id) }

        // When
        sut.close(user: "local")
        sut.close(user: "fable")
        let after = await guest.ask("deckit-shell:seat-input", pointer())
        let changed = try await sut.settings(idleTime: 0, asking: false)

        // Then
        #expect(closed == [seat.id] && sut.list().count == 1)
        #expect(kind(after) == "REFUSED")
        #expect(changed == SeatSettings(idleTime: 0, asking: false))
        #expect(try sut.isIdle(try #require(sut.local)))
        #expect(throws: CallError.self) { try self.sut.isIdle(seat) }
    }

    // MARK: - Private
    private func started() async throws {
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [],
            sources: [],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        await sut.start()
        try await core.addUser(User(id: "fable", name: "Fable"))
        let key = AuthorizedKey(scheme: .ed25519, key: privateKey.publicKey.rawRepresentation, name: "test")
        try await core.addKey(key, to: "fable")
    }

    @discardableResult
    private func serve() throws -> SeatTeller {
        let events = [
            "pointer": SeatEvent(
                types: ["move", "down", "up", "scroll"],
                fields: [Field("x", .number, optional: true), Field("y", .number, optional: true),
                         Field("button", .integer, optional: true)]
            ),
            "key": SeatEvent(types: ["down", "up"], fields: [Field("code", .string), Field("key", .string)])
        ]
        let reads = ["desktop": [Field("depth", .integer, optional: true)]]
        return try sut.serve(
            input: ({ [unowned self] seat, event in
                let x = event["x"]?.number.map { "\(Int($0))" } ?? ""
                handed.append("\(seat.id) \(event["event"]?.text ?? "") \(event["type"]?.text ?? "") \(x) "
                    + (event["source"]?.text ?? ""))
                return .object(["by": .string(seat.id)])
            }, events: events),
            read: ({ seat, _ in .string("desktop for \(seat.id)") }, reads: reads),
            tells: tells
        )
    }

    // `fable` admitted over a transport of its own by a proof signed with the test's key.
    private func admit(
        asking: () -> Void = {},
        whenEnds: (@escaping () -> Void) -> Void = { _ in }
    ) async throws -> (effects: [EffectAnswer], seat: OpenSeat) {
        transports += 1
        let transport = "t\(transports)"
        let nonce = Data(repeating: 7, count: 32)
        let challenge = try await core.challenge(transport: transport, nonce: nonce, binding: Data())
        let transcript = Data("deckit-authenticate-1".utf8) + [0] + Data("fable".utf8) + [0]
            + (Data(base64Encoded: challenge.challenge) ?? Data()) + nonce
        let proof = SeatProof(
            transport: transport,
            principal: "fable",
            scheme: "ed25519",
            key: privateKey.publicKey.rawRepresentation,
            signature: try privateKey.signature(for: transcript)
        )
        return try await sut.admit(proof, asking: asking, whenEnds: whenEnds)
    }

    private func refusal(_ call: () async throws -> Void) async -> CallError? {
        do {
            try await call()
            return nil
        } catch {
            return CallError(error)
        }
    }

    private func pointer() -> JSONValue {
        .object(["event": .string("pointer"), "type": .string("down"), "x": .number(4), "y": .number(8)])
    }

    private func kind(_ answer: JSONValue) -> String? {
        answer.members?["error"]?.members?["kind"]?.text
    }

    // What the guest's page was told on the seat's output.
    private func outputs() -> [JSONValue] {
        guest.messages.compactMap { message in
            guard message.members?["channel"] == .string("deckit-shell:seat-output") else { return nil }
            return message.members?["payload"]
        }
    }
}

// Whoever is at the machine, as the test answers for them: each ask kept by the user's id, and each cancelled counted.
@MainActor
final class FakeSitting: MachineSitting {
    var answer: @MainActor (User) async throws -> Bool = { _ in false }
    private(set) var asked: [String] = []
    private(set) var cancelled = 0

    func ask(toSit user: User) async throws -> Bool {
        asked.append(user.id)
        do {
            return try await answer(user)
        } catch is CancellationError {
            cancelled += 1
            throw CancellationError()
        }
    }
}
