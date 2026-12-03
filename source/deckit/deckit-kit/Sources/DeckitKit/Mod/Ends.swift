//
//  Ends.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// The mod's ends of its connections, as a page's are, its run one lifecycle, the 0th: each for a name, a mod id or an
// interface. The interfaces the mod uses connect as the lifecycle begins, and what listens for a refusal of one hears
// each, the last at once while no connection by it stands. A mod by its id connects as `reach` asks, until as many
// `release`s let it go or the lifecycle ends: `reach` answers its exports once it stands, and is refused with the first
// refusal, which lets the ask go. Exports given answer each connection for their name from then on.
@MainActor
final class Ends {
    // An export: `connect` makes the exports for a connection, `disconnect` hears it end while the lifecycle lasts.
    struct Export {
        let connect: @MainActor (Exports.Connection) throws -> Value
        let disconnect: (@MainActor (Exports.Connection) -> Void)?
    }

    // A mod reached by its id: how many reaches of it are not let go, whether the core holds the ask, the reaches that
    // wait for its connection, and what was asked of the app for it last, so what is asked after it goes after it.
    private struct Reached {
        var count = 0
        var asked = false
        var pending: [CheckedContinuation<Value, any Error>] = []
        var order: Task<Void, Never>?
    }

    // MARK: - Property
    private static let lifecycle: JSONValue = .number(0)

    private let connection: Connection
    private let run: JSONValue
    private var ends: [Int: ConnectionEnd] = [:]
    private var endedThere: Set<Int> = []
    private var exporting: [String: Export] = [:]
    private var exported: [Int: (export: Export, connection: Exports.Connection)] = [:]
    private var listening: [String: [Int: @MainActor (Value) async -> (@MainActor () -> Void)?]] = [:]
    private var refusing: [String: [Int: @MainActor (DeckitError) -> Void]] = [:]
    private var refusals: [String: DeckitError] = [:]
    private var reaching: [String: Reached] = [:]
    private var next = 0
    private var begun = false

    // MARK: - Initializer
    init(connection: Connection, run: JSONValue) {
        self.connection = connection
        self.run = run
    }

    // MARK: - Public
    // The lifecycle begins: the connections that stand are opened, and the refusals told kept.
    func begin() async throws {
        begun = true
        let answered = try await connection.ask(
            Channels.DeckitConnection.begin.name,
            .object(["run": run, "lifecycle": Self.lifecycle])
        )
        guard case let .array(told) = answered else { return }
        for case let .object(one) in told { opened(one) }
    }

    func give(_ named: String, _ export: Export) {
        exporting[named] = export
    }

    // The interfaces the run listens for, each by the lifecycle that does.
    func awaited() -> JSONValue {
        let named = listening.filter { !$0.value.isEmpty }.keys
        return .object(Dictionary(uniqueKeysWithValues: named.map { (JSONName($0), Self.lifecycle) }))
    }

    // The lifecycle has ended: its connections end with no hook called, as do those of its exports, the reaches that
    // wait are refused ENDED, and the app is told.
    func leave() {
        guard begun else { return }
        begun = false
        for end in ends.values { end.end() }
        ends = [:]
        exported = [:]
        exporting = [:]
        let ended = DeckitError.call("ENDED", "the lifecycle that reached it has ended")
        for reached in reaching.values { for waiting in reached.pending { waiting.resume(throwing: ended) } }
        reaching = [:]
        listening = [:]
        refusing = [:]
        refusals = [:]
        connection.send(.tell(
            channel: Channels.DeckitConnection.end.name,
            body: .object(["run": run, "lifecycle": Self.lifecycle])
        ))
    }

    // What the app told the run of its connections: whether it was one.
    func heard(_ channel: String, _ body: JSONValue) -> Bool {
        guard case let .object(members) = body else { return false }
        switch channel {
        case Channels.DeckitConnection.connected.name:
            if begun { opened(members) }

        case Channels.DeckitConnection.unreached.name:
            if let name = members["name"]?.text { refuse(name, members["refusal"] ?? .null) }

        case Channels.DeckitConnection.disconnected.name:
            ended(Int(members["id"]?.number ?? 0))

        case Channels.DeckitConnection.released.name:
            let (id, number) = (Int(members["connection"]?.number ?? 0), Int(members["number"]?.number ?? 0))
            ends[id]?.letGo(number, Int(members["count"]?.number ?? 0))

        default:
            return false
        }
        return true
    }

    // What the app asks the run of its connections, or nil where it is not one.
    func asked(_ channel: String, _ body: JSONValue) async throws -> JSONValue? {
        guard case let .object(members) = body else { return nil }
        switch channel {
        case Channels.DeckitConnection.connect.name:
            return try connect(members)

        case Channels.DeckitConnection.called.name:
            guard let end = ends[Int(members["connection"]?.number ?? 0)] else {
                throw DeckitError.call("ENDED", "the connection has ended")
            }
            return try await end.called(Int(members["number"]?.number ?? 0), members["args"] ?? .null)

        default:
            return nil
        }
    }

    func listen(_ named: String, _ connected: @escaping @MainActor (Value) async -> (@MainActor () -> Void)?) -> Off {
        next += 1
        let id = next
        listening[named, default: [:]][id] = connected
        for end in ends.values where end.dependent && end.name == named { hand(end, connected) }
        return Off { [weak self] in self?.listening[named]?[id] = nil }
    }

    func listenRefusals(_ named: String, _ refused: @escaping @MainActor (DeckitError) -> Void) -> Off {
        next += 1
        let id = next
        refusing[named, default: [:]][id] = refused
        if let last = refusals[named] { refused(last) }
        return Off { [weak self] in self?.refusing[named]?[id] = nil }
    }

    // One more reach of the mod `id`: answers the exports of its connection once it stands, at once where it does, and
    // asks the core where it does not hold the ask.
    func reach(_ id: String) async throws -> Value {
        guard begun else { throw DeckitError.call("ENDED", "the lifecycle has ended") }
        reaching[id, default: Reached()].count += 1
        let standing = ends.values.first { $0.dependent && $0.name == id }
        if let standing, reaching[id]?.asked == true { return standing.exports }
        return try await withCheckedThrowingContinuation { waiting in
            reaching[id]?.pending.append(waiting)
            guard reaching[id]?.asked == false else { return }
            reaching[id]?.asked = true
            Task {
                do {
                    _ = try await self.ask(Channels.DeckitConnection.reach, id)
                } catch {
                    guard var reached = self.reaching[id] else { return }
                    let pending = reached.pending
                    reached.asked = false
                    reached.pending = []
                    reached.count -= pending.count
                    self.reaching[id] = reached
                    let refused = error as? DeckitError ?? DeckitError(String(describing: error))
                    let atCall = DeckitError(stage: "call", kind: refused.kind, refused.message)
                    for waiting in pending { waiting.resume(throwing: atCall) }
                }
            }
        }
    }

    // One reach of the mod `id` let go: once none is left, the core lets the ask go, and the reaches that still wait
    // are refused CANCELLED. Answered once the app took what it was asked.
    func release(_ id: String) async throws {
        guard var reached = reaching[id], reached.count > 0 else { return }
        reached.count -= 1
        guard reached.count == 0, reached.asked else {
            reaching[id] = reached
            await reached.order?.value
            return
        }
        let pending = reached.pending
        reached.asked = false
        reached.pending = []
        reaching[id] = reached
        let gone = DeckitError.call("CANCELLED", "\(id) was let go before it connected")
        for waiting in pending { waiting.resume(throwing: gone) }
        _ = try await ask(Channels.DeckitConnection.releaseReach, id)
    }

    // MARK: - Private
    // A connection the mod depends on, its exports read and handed to the reaches that wait for it and to what listens
    // for its name, as it comes and goes; or one its service refused.
    private func opened(_ told: [JSONName: JSONValue]) {
        guard let name = told["name"]?.text else { return }
        if let refusal = told["refusal"] { return refuse(name, refusal) }
        let id = Int(told["id"]?.number ?? 0)
        let end = ConnectionEnd(id: id, name: name, dependent: true, connection: connection, run: run)
        end.exports = end.materialize(told["exports"] ?? .null)
        ends[id] = end
        refusals[name] = nil
        let pending = reaching[name]?.pending ?? []
        reaching[name]?.pending = []
        for waiting in pending { waiting.resume(returning: end.exports) }
        for listener in (listening[name] ?? [:]).values { hand(end, listener) }
    }

    // A refusal told for `named`: a mod reached by its id refuses the reaches that wait for it and the ask goes, so a
    // later reach asks again; an interface's goes to what listens for its refusals.
    private func refuse(_ named: String, _ refusal: JSONValue) {
        guard begun else { return }
        let error = Connection.error(refusal)
        if var reached = reaching[named] {
            guard reached.asked else { return }
            let pending = reached.pending
            reached.asked = false
            reached.pending = []
            reached.count -= pending.count
            reaching[named] = reached
            Task { _ = try? await self.ask(Channels.DeckitConnection.releaseReach, named) }
            for waiting in pending { waiting.resume(throwing: error) }
            return
        }
        refusals[named] = error
        for listener in (refusing[named] ?? [:]).values { listener(error) }
    }

    // The exports for a new connection, made by the `connect` of the exports given for its name, or none once they
    // are not.
    private func connect(_ asked: [JSONName: JSONValue]) throws -> JSONValue {
        guard let name = asked["name"]?.text, let export = exporting[name] else { return .null }
        let credential = asked["credential"]?.members
        let permissions: [String] = if case let .array(all)? = credential?["permissions"] {
            all.compactMap(\.text)
        } else {
            []
        }
        let connection = Exports.Connection(
            mod: .init(name: asked["mod"]?.members?["name"]?.text ?? ""),
            credential: .init(mod: credential?["mod"]?.text ?? "", permissions: permissions)
        )
        let exports = try export.connect(connection)
        let id = Int(asked["id"]?.number ?? 0)
        let end = ConnectionEnd(id: id, name: name, dependent: false, connection: self.connection, run: run)
        let described = try end.describe(exports)
        ends[id] = end
        exported[id] = (export, connection)
        return described
    }

    // The connection has ended: the mod's end hears it, and its tables are dropped.
    private func ended(_ id: Int) {
        guard let end = ends.removeValue(forKey: id) else { return }
        end.end()
        endedThere.insert(id)
        if end.dependent {
            for cleanup in end.cleanups { cleanup() }
        } else if let (export, connection) = exported.removeValue(forKey: id) {
            export.disconnect?(connection)
        }
    }

    // The exports go to a listener, and what it answers is called as the connection ends while the lifecycle lasts, at
    // once where the other end ended it while the listener ran.
    private func hand(_ end: ConnectionEnd, _ listener: @escaping @MainActor (Value) async -> (@MainActor () -> Void)?) {
        Task {
            guard let cleanup = await listener(end.exports) else { return }
            if self.ends[end.id] === end {
                end.cleanups.append(cleanup)
            } else if self.endedThere.contains(end.id) {
                cleanup()
            }
        }
    }

    // `channel` asked of the app for the reach of `id`, after what was asked for it before.
    private func ask(_ channel: Channel, _ id: String) async throws -> JSONValue {
        let previous = reaching[id]?.order
        let body: JSONValue = .object(["run": run, "lifecycle": Self.lifecycle, "target": .string(id)])
        let asked = Task {
            await previous?.value
            return try await connection.ask(channel.name, body)
        }
        reaching[id, default: Reached()].order = Task { _ = try? await asked.value }
        return try await asked.value
    }
}

private extension JSONValue {
    var text: String? {
        if case let .string(text) = self { text } else { nil }
    }

    var number: Double? {
        if case let .number(number) = self { number } else { nil }
    }

    var members: [JSONName: JSONValue]? {
        if case let .object(members) = self { members } else { nil }
    }
}
