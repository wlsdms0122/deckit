//
//  Seats.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit
import DeckitWire

// The seats, as the core opens them: where a user sits while a run of theirs is hosted, and the local one, whose
// devices are this machine's hardware. It keeps each seat's clock and whose seat a sender's is, and hands what a seat
// does and reads to what the shell serves, with the seat; it handles no input and reads nothing itself. A seat's
// `source` names its set of devices, a word made as it opens that says who to no one: every event that enters for the
// seat carries it. Every channel is held to the seat permission, which the job of a user alone holds.
@MainActor
public final class Seats {
    // MARK: - Property
    // What a seat's devices did, handed with the seat, `{ event, type, ..., source }`: what the seat can see happened.
    public typealias Input = @MainActor (OpenSeat, [JSONName: JSONValue]) async throws -> JSONValue
    // An output asked once, `{ of, ... }`, with the seat.
    public typealias Read = @MainActor (OpenSeat, [JSONName: JSONValue]) async throws -> JSONValue

    // The user whose devices are this machine's hardware.
    private static let localUser = "local"
    // How long an admission waits for whoever is at the machine.
    private static let askTime: Duration = .seconds(60)
    private static let channels = [
        Channels.DeckitSeat.input,
        Channels.DeckitSeat.read,
        Channels.DeckitSeat.watch,
        Channels.DeckitSeat.output
    ]

    private let core: Core
    private let passage: Passage
    private let identity: Identity
    private let runner: Runner
    private let machine: any MachineSitting
    private let log: Log
    private let name: String
    // A user's id -> its seat, in the order they opened.
    private var seats: [String: OpenSeat] = [:]
    private var order: [String] = []
    // A seat's id -> when its devices last gave input.
    private var clocks: [String: ContinuousClock.Instant] = [:]
    // A seat's id -> the names of the outputs it is told of.
    private var watching: [String: Set<String>] = [:]
    private var openListeners: [Int: (OpenSeat) -> Void] = [:]
    private var closeListeners: [Int: (OpenSeat) -> Void] = [:]
    private var listeners = 0
    private var input: Input?
    private var read: Read?
    private var events: [String: SeatEvent] = [:]
    private var reads: [String: [Field]] = [:]
    private var tells: [String: SeatTell] = [:]
    private var idleTime: TimeInterval
    public private(set) var local: OpenSeat?

    // MARK: - Initializer
    // `name` is what a person reads of the local user until one is kept, `kept` the seats' settings the core started
    // with.
    public init(
        core: Core,
        passage: Passage,
        identity: Identity,
        runner: Runner,
        machine: any MachineSitting,
        kept: SeatSettings,
        name: String,
        log: Log
    ) {
        self.core = core
        self.passage = passage
        self.identity = identity
        self.runner = runner
        self.machine = machine
        self.name = name
        self.log = log
        idleTime = kept.idleTime
        passage.declare(Self.channels)
        listen()
        runner.onOutside { [weak self] run in
            if run.state == .notRunning { self?.close(user: run.mod) }
        }
    }

    // MARK: - Public
    // The local user is kept from the first start on and sits at the local seat from every start on. Returns once the
    // seat is open; a core that refuses either leaves no local seat.
    public func start() async {
        do {
            if !(try await core.users()).contains(where: { user in user.id == Self.localUser }) {
                try await core.addUser(User(id: Self.localUser, name: name))
            }
            local = open(try await core.openLocalSeat(for: Self.localUser))
        } catch {
            log.error("the local seat did not open: \(error)")
        }
    }

    // Every seat open, in the order they opened.
    public func list() -> [OpenSeat] {
        order.compactMap { user in seats[user] }
    }

    // `listener(seat)` is told of each seat as it opens, or as it closes. Each answers its off.
    @discardableResult
    public func onOpen(_ listener: @escaping (OpenSeat) -> Void) -> () -> Void {
        listeners += 1
        let key = listeners
        openListeners[key] = listener
        return { [weak self] in self?.openListeners[key] = nil }
    }

    @discardableResult
    public func onClose(_ listener: @escaping (OpenSeat) -> Void) -> () -> Void {
        listeners += 1
        let key = listeners
        closeListeners[key] = listener
        return { [weak self] in self?.closeListeners[key] = nil }
    }

    // Whether the seat's devices gave no input for the idle time.
    public func isIdle(_ seat: OpenSeat) throws -> Bool {
        let since = clocks[try opened(seat).id] ?? .now
        return since.duration(to: .now) >= .seconds(idleTime)
    }

    // The seats' settings as the core keeps them: each that is given is set and kept first.
    public func settings(idleTime: TimeInterval? = nil, asking: Bool? = nil) async throws -> SeatSettings {
        let kept = try await core.setSeatSettings(idleTime: idleTime, asking: asking)
        self.idleTime = kept.idleTime
        return kept
    }

    // The entry: what a seat's devices did, handed to what the shell serves with the seat's `source`. It is the seat's
    // input whatever carried it, so its clock is stamped here and nowhere else.
    public func input(_ seat: OpenSeat, _ event: [JSONName: JSONValue]) async throws -> JSONValue {
        let at = try opened(seat)
        clocks[at.id] = .now
        let input = try need(input, "input")
        var event = event
        event["source"] = .string(at.source)
        return try await input(at, event)
    }

    // What the shell answers the entry and the outputs with from now on: `input` with the kinds of device it takes,
    // `read` with the outputs it reads, and the outputs it tells. Each answer is served once and each name named once.
    // Answers what tells a seat an output: one that watches it is told.
    public func serve(
        input: (Input, events: [String: SeatEvent])? = nil,
        read: (Read, reads: [String: [Field]])? = nil,
        tells: [String: SeatTell] = [:]
    ) throws -> SeatTeller {
        if input != nil, self.input != nil { throw SeatsError("the seats are served input already") }
        if read != nil, self.read != nil { throw SeatsError("the seats are served read already") }
        let names = Array((input?.events ?? [:]).keys.filter { events[$0] != nil })
            + Array((read?.reads ?? [:]).keys.filter { reads[$0] != nil })
            + Array(tells.keys.filter { self.tells[$0] != nil })
        if let again = names.first { throw SeatsError("\(again) is named already") }
        if let input {
            self.input = input.0
            events.merge(input.events) { kept, _ in kept }
        }
        if let read {
            self.read = read.0
            reads.merge(read.reads) { kept, _ in kept }
        }
        self.tells.merge(tells) { kept, _ in kept }
        // A seat open already is told from now on what a seat is told from the moment it opens.
        for (name, told) in tells where told.on {
            for seat in watching.keys { watching[seat]?.insert(name) }
        }

        return SeatTeller { [weak self] seat, of, data in try self?.tell(seat, of: of, data) }
    }

    // A party's proof handed to the core, which seats its user at once or, as the seats' settings have it, has it ask
    // to sit. `asking()` is told once the admission waits for that answer, which is no where none came in time, or
    // the party left, as `whenEnds(listener)` hears. Answers the effects and the seat once the user sits; throws what
    // the core refused.
    public func admit(
        _ proof: SeatProof,
        asking: () -> Void,
        whenEnds: (@escaping () -> Void) -> Void
    ) async throws -> (effects: [EffectAnswer], seat: OpenSeat) {
        let effects: (AdmissionAnswer) -> [EffectAnswer] = { admission in admission.effects ?? [] }
        var admission = try await runner.ask({ core in
            try await core.verify(
                transport: proof.transport,
                principal: proof.principal,
                scheme: proof.scheme,
                key: proof.key,
                signature: proof.signature
            )
        }, effects: effects)
        if let user = admission.asking {
            asking()
            let allow = await ask(user, whenEnds: whenEnds)
            admission = try await runner.ask({ core in
                try await core.answer(transport: proof.transport, allow: allow)
            }, effects: effects)
        }
        guard let seat = admission.seat else { throw CallError("no seat was opened", kind: "REFUSED", stage: "call") }

        return (admission.effects ?? [], open(seat))
    }

    // The seat of `user` closes, as the run hosted for it reached not running. The local seat stays.
    public func close(user: String) {
        guard let closing = seats[user], !closing.local else { return }
        seats[user] = nil
        order.removeAll { id in id == user }
        clocks[closing.id] = nil
        watching[closing.id] = nil
        for listener in closeListeners.values { listener(closing) }
    }

    // MARK: - Private
    private func open(_ seat: Seat) -> OpenSeat {
        let opening = OpenSeat(id: seat.id, user: seat.user, local: seat.local, source: UUID().uuidString)
        if seats[seat.user.id] == nil { order.append(seat.user.id) }
        seats[seat.user.id] = opening
        clocks[opening.id] = .now
        watching[opening.id] = Set(tells.filter { _, told in told.on }.keys)
        for listener in openListeners.values { listener(opening) }
        return opening
    }

    // The seat as it is kept, for one the shell names: refused for one that is not open.
    private func opened(_ seat: OpenSeat) throws -> OpenSeat {
        guard let kept = seats[seat.user.id], kept.id == seat.id else {
            throw CallError("no such seat is open", kind: "NOT_FOUND", stage: "call")
        }
        return kept
    }

    // The seat a page sits at: refused for one that sits at none.
    private func seat(from page: any Page) throws -> OpenSeat {
        guard let seat = seats[try identity.mod(from: page).id] else {
            throw CallError.refused("only a user at a seat asks this")
        }
        return seat
    }

    private func need<Answer>(_ answer: Answer?, _ name: String) throws -> Answer {
        guard let answer else { throw CallError.refused("nothing here answers a seat's \(name)") }
        return answer
    }

    // Whether whoever is at the machine lets `user` sit: no once the ask time has passed or the party left, and for an
    // ask that throws. The ask is cancelled once answered.
    private func ask(_ user: User, whenEnds: (@escaping () -> Void) -> Void) async -> Bool {
        let machine = machine
        let log = log
        let asking = Task { @MainActor in try await machine.ask(toSit: user) }
        let once = Once()
        defer { asking.cancel() }

        return await withCheckedContinuation { continuation in
            let timer = Task { @MainActor in
                try await Task.sleep(for: Self.askTime)
                once.answer(false, to: continuation)
            }
            once.done = { timer.cancel() }
            whenEnds { once.answer(false, to: continuation) }
            Task { @MainActor in
                do {
                    once.answer(try await asking.value, to: continuation)
                } catch {
                    log.error("the ask to sit failed: \(error)")
                    once.answer(false, to: continuation)
                }
            }
        }
    }

    private func tell(_ seat: OpenSeat, of output: String, _ data: [JSONName: JSONValue]) throws {
        guard let told = tells[output] else { throw SeatsError("a seat is told no output \(output)") }
        let channel = Channel(
            name: "the output \(output)", to: .page, fields: told.fields, reply: false, sync: false, guard: nil
        )
        if let problem = channel.problem(of: .object(data)) { throw SeatsError(problem) }
        guard watching[seat.id]?.contains(output) == true, seats[seat.user.id] == seat, !seat.local,
            let page = identity.page(of: seat.user.id)
        else { return }
        var payload = data
        payload["of"] = .string(output)
        passage.tell(page, on: Channels.DeckitSeat.output, .object(payload))
    }

    // What `names` holds under `name`: refused for a name it has not.
    private func row<Row>(_ names: [String: Row], _ name: String, _ what: String) throws -> Row {
        guard let row = names[name] else {
            throw CallError("\(what) is not \(name)", kind: "INVALID_ARGUMENT", stage: "call")
        }
        return row
    }

    // What was sent beside a row's name is that row's `fields` and no other.
    private func hold(_ name: String, _ fields: [Field], _ sent: [JSONName: JSONValue]) throws {
        let channel = Channel(name: name, to: .main, fields: fields, reply: true, sync: false, guard: nil)
        if let problem = channel.problem(of: .object(sent)) {
            throw CallError(problem, kind: "INVALID_ARGUMENT", stage: "call")
        }
    }

    private func listen() {
        passage.answer(Channels.DeckitSeat.input) { [unowned self] payload, page in
            let seat = try seat(from: page)
            _ = try need(input, "input")
            let event = payload["event"]?.text ?? ""
            let type = payload["type"]?.text ?? ""
            let row = try row(events, event, "what a seat's devices do")
            try hold(event, row.fields, payload.filter { key, _ in key != "event" && key != "type" })
            guard row.types.contains(type) else {
                let types = row.types.joined(separator: ", ")
                throw CallError("a \(event) event is one of \(types)", kind: "INVALID_ARGUMENT", stage: "call")
            }
            return try await input(seat, payload)
        }
        passage.answer(Channels.DeckitSeat.read) { [unowned self] payload, page in
            let seat = try seat(from: page)
            let read = try need(read, "read")
            let of = payload["of"]?.text ?? ""
            try hold(of, try row(reads, of, "what a seat reads"), payload.filter { key, _ in key != "of" })
            return try await read(seat, payload)
        }
        passage.answer(Channels.DeckitSeat.watch) { [unowned self] payload, page in
            let seat = try seat(from: page)
            let of = payload["of"]?.text ?? ""
            _ = try row(tells, of, "what a seat is told of")
            if payload["on"] == .bool(true) {
                watching[seat.id]?.insert(of)
            } else {
                watching[seat.id]?.remove(of)
            }
            return .bool(true)
        }
    }
}

// A seat open, `{ id, user, local }` as the core keeps it, with the `source` of its devices.
public struct OpenSeat: Equatable, Sendable {
    public let id: String
    public let user: User
    public let local: Bool
    public let source: String
}

// A kind of device the shell takes: the `types` of its events and the `fields` beside `event` and `type`.
public struct SeatEvent: Sendable {
    public let types: [String]
    public let fields: [Field]

    public init(types: [String], fields: [Field]) {
        self.types = types
        self.fields = fields
    }
}

// An output the shell tells: the `fields` it tells beside `of`, and `on`, whether a seat is told it from the moment it
// opens.
public struct SeatTell: Sendable {
    public let fields: [Field]
    public let on: Bool

    public init(fields: [Field], on: Bool) {
        self.fields = fields
        self.on = on
    }
}

// What tells a seat an output `of`, with what that output tells: throws for no output or what is not its fields.
@MainActor
public struct SeatTeller {
    let told: @MainActor (OpenSeat, String, [JSONName: JSONValue]) throws -> Void

    public func tell(_ seat: OpenSeat, of output: String, _ data: [JSONName: JSONValue] = [:]) throws {
        try told(seat, output, data)
    }
}

// What a party proves it is the principal by, over its transport connection.
public struct SeatProof: Sendable {
    public let transport: String
    public let principal: String
    public let scheme: String
    public let key: Data
    public let signature: Data

    public init(transport: String, principal: String, scheme: String, key: Data, signature: Data) {
        self.transport = transport
        self.principal = principal
        self.scheme = scheme
        self.key = key
        self.signature = signature
    }
}

// What the shell served the seats that they do not take.
public struct SeatsError: Error, CustomStringConvertible {
    public let description: String

    init(_ description: String) {
        self.description = description
    }
}

// An answer given once: the first resumes the continuation and runs `done`, the rest are dropped.
@MainActor
private final class Once {
    var done: () -> Void = {}
    private var answered = false

    func answer(_ allow: Bool, to continuation: CheckedContinuation<Bool, Never>) {
        guard !answered else { return }
        answered = true
        done()
        continuation.resume(returning: allow)
    }
}
