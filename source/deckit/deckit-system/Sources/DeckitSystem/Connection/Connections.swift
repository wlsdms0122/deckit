//
//  Connections.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// Connections between mods, as the core judges them: the core says which stand and whether a message on one goes, and
// what crosses goes from page to page through here, never read. A connection is handed to its client while it stands,
// and so is one its service refused, with why: one that ended while its exports were asked for is left out. The
// service is handed the client's name and credential; the client, the name alone. A reach by id and a call are told
// `requests` as the asking mod's of the other.
@MainActor
public final class Connections {
    // MARK: - Property
    private static let kind = /^[A-Z][A-Z_]*$/

    private let core: Core
    private let passage: Passage
    private let identity: Identity
    private let runner: Runner
    private let requests: Requests
    // The ids of the connections that stand, as the core told them.
    private var standing: Set<Int> = []

    // The channels it declares as deckit's own.
    private static let channels = [
        Channels.DeckitConnection.begin,
        Channels.DeckitConnection.end,
        Channels.DeckitConnection.reach,
        Channels.DeckitConnection.releaseReach,
        Channels.DeckitConnection.call,
        Channels.DeckitConnection.release,
        Channels.DeckitConnection.connect,
        Channels.DeckitConnection.connected,
        Channels.DeckitConnection.unreached,
        Channels.DeckitConnection.disconnected,
        Channels.DeckitConnection.called,
        Channels.DeckitConnection.released
    ]

    // MARK: - Initializer
    public init(core: Core, passage: Passage, identity: Identity, runner: Runner, requests: Requests) {
        self.core = core
        self.passage = passage
        self.identity = identity
        self.runner = runner
        self.requests = requests
        passage.declare(Self.channels)
        listen()
        runner.handleEffects { [weak self] answer in self?.act(answer) }
    }

    // MARK: - Public
    // MARK: - Private
    private func act(_ answer: EffectAnswer) {
        switch answer.effect {
        case let .connect(connection):
            standing.insert(connection.id)
            Task {
                guard let opened = await open(connection), let page = identity.page(of: connection.client.principal),
                    opened["refusal"] != nil || standing.contains(connection.id)
                else {
                    return
                }
                var told = opened
                told["lifecycle"] = .number(Double(connection.client.lifecycle))
                passage.tell(page, on: Channels.DeckitConnection.connected, .object(told))
            }

        case let .wait(name, client, _), let .refuse(name, client, _):
            guard let refusal = answer.refusal, let page = identity.page(of: client.principal) else { return }
            passage.tell(page, on: Channels.DeckitConnection.unreached, .object([
                "lifecycle": .number(Double(client.lifecycle)),
                "name": .string(name),
                "refusal": CallError(refusal).value
            ]))

        case let .disconnect(connection):
            standing.remove(connection.id)
            for end in [connection.client, connection.service] {
                guard let page = identity.page(of: end.principal) else { continue }
                passage.tell(page, on: Channels.DeckitConnection.disconnected, .object([
                    "id": .number(Double(connection.id))
                ]))
            }

        default:
            break
        }
    }

    // The exports the connection reaches, as its service's page answers them for it, or why it refused them: the core
    // keeps it down from then on, a refusal at call of the kind the service threw, REFUSED for none or for one that is
    // not a kind. One whose service's lifecycle ended while they were asked for, or that is not asked, is nil.
    private func open(_ connection: Connection) async -> [JSONName: JSONValue]? {
        let named: [JSONName: JSONValue] = ["id": .number(Double(connection.id)), "name": .string(connection.name)]
        guard let page = identity.page(of: connection.service.principal) else { return nil }
        let client = connection.client.principal
        do {
            let exports = try await passage.ask(page, on: Channels.DeckitConnection.connect, .object([
                "id": .number(Double(connection.id)),
                "name": .string(connection.name),
                "mod": .object(["name": .string(runner.mod(of: client)?.manifest.name ?? client)]),
                "lifecycle": .number(Double(connection.service.lifecycle)),
                "credential": .object([
                    "mod": .string(connection.credential.principal),
                    "permissions": .array(connection.credential.permissions.map(JSONValue.string))
                ])
            ]))
            guard exports != .null else { return nil }

            return named.merging(["exports": exports]) { _, exports in exports }
        } catch {
            guard standing.remove(connection.id) != nil else { return nil }
            let core = core
            Task { try? await core.refuse(connection.id) }
            let thrown = CallError(error)
            let kind = thrown.kind.flatMap { kind in kind.wholeMatch(of: Self.kind) == nil ? nil : kind } ?? "REFUSED"
            let refusal = CallError("\(connection.name) did not connect: \(thrown.message)", kind: kind, stage: "call")

            return named.merging(["refusal": refusal.value]) { _, refusal in refusal }
        }
    }

    // The end of the connection other than the page's run, which the core says the message goes to.
    private func route(_ payload: [JSONName: JSONValue], from page: any Page) async throws -> Endpoint {
        let mod = try identity.mod(from: page).id
        let run = Int(payload["run"]?.number ?? 0)
        let connection = Int(payload["connection"]?.number ?? 0)

        return try await core.route(from: mod, run: run, connection: connection)
    }

    // A lifecycle connects to the interfaces it uses as it begins, and to a mod by its id as it asks, until it lets it
    // go. A reach and its release are asked through the runner, which does what the core answers: the mod reached
    // launches if it does not run.
    private func listen() {
        passage.answer(Channels.DeckitConnection.begin) { [weak self] payload, page in
            guard let self else { return .array([]) }
            let mod = try identity.mod(from: page).id
            let (run, lifecycle) = (Int(payload["run"]?.number ?? 0), Int(payload["lifecycle"]?.number ?? 0))
            let connections = try await core.begin(mod, run: run, lifecycle: lifecycle)
            standing.formUnion(connections.map(\.id))
            let opening = connections.map { connection in Task { await self.open(connection) } }
            var opened: [JSONValue] = []
            for task in opening {
                guard let one = await task.value else { continue }
                let id = Int(one["id"]?.number ?? 0)
                if one["refusal"] != nil || standing.contains(id) { opened.append(.object(one)) }
            }

            return .array(opened)
        }
        passage.hear(Channels.DeckitConnection.end) { [weak self] payload, page in
            guard let self, let mod = identity.mod(of: page)?.id else { return }
            let (run, lifecycle) = (Int(payload["run"]?.number ?? 0), Int(payload["lifecycle"]?.number ?? 0))
            runner.send({ core in try await core.ended(mod, run: run, lifecycle: lifecycle) }, "connection-end")
        }
        passage.answer(Channels.DeckitConnection.reach) { [weak self] payload, page in
            guard let self else { return .null }
            let mod = try identity.mod(from: page).id
            let (run, lifecycle) = (Int(payload["run"]?.number ?? 0), Int(payload["lifecycle"]?.number ?? 0))
            let target = payload["target"]?.text ?? ""
            requests.tell(from: mod, to: target)
            try await runner.ask { core in try await core.reach(target, from: mod, run: run, lifecycle: lifecycle) }

            return .null
        }
        passage.answer(Channels.DeckitConnection.releaseReach) { [weak self] payload, page in
            guard let self else { return .null }
            let mod = try identity.mod(from: page).id
            let (run, lifecycle) = (Int(payload["run"]?.number ?? 0), Int(payload["lifecycle"]?.number ?? 0))
            let target = payload["target"]?.text ?? ""
            try await runner.ask { core in try await core.release(target, from: mod, run: run, lifecycle: lifecycle) }

            return .null
        }
        passage.answer(Channels.DeckitConnection.call) { [weak self] payload, page in
            guard let self else { return .null }
            let other = try await route(payload, from: page)
            requests.tell(from: try identity.mod(from: page).id, to: other.principal)
            guard let callee = identity.page(of: other.principal) else { throw ConnectionError.ended }

            return try await passage.ask(callee, on: Channels.DeckitConnection.called, .object([
                "connection": payload["connection"] ?? .null,
                "number": payload["number"] ?? .null,
                "args": payload["args"] ?? .null
            ]))
        }
        passage.hear(Channels.DeckitConnection.release) { [weak self] payload, page in
            Task { [weak self] in
                guard let self, let other = try? await route(payload, from: page),
                    let holder = identity.page(of: other.principal)
                else {
                    return
                }
                passage.tell(holder, on: Channels.DeckitConnection.released, .object([
                    "connection": payload["connection"] ?? .null,
                    "number": payload["number"] ?? .null,
                    "count": payload["count"] ?? .null
                ]))
            }
        }
    }
}
