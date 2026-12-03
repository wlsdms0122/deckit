//
//  ModHost.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// A native mod's run in its process, as a page's runner runs a mod: it asks `load`, checks the contract's major, tells
// what it read, makes the instance once and starts it, and tells the run started; a problem is told against the run,
// and a start that fails tells it did not start. Asked to stop, it stops the instance once, without waiting on a start
// still going, and cuts its handle. What the app tells the run goes to its handle.
@MainActor
final class ModHost {
    // MARK: - Property
    // The major of the mod contract this kit speaks.
    static let major = 1

    private let type: NativeMod.Type
    private let connection: Connection
    private var run: JSONValue?
    private var instance: NativeMod?
    private var handle: DeckitHandle?
    private var stopping: Task<Void, Never>?
    private var failures: [String] = []

    // MARK: - Initializer
    init(_ type: NativeMod.Type, connection: Connection) {
        self.type = type
        self.connection = connection
    }

    // MARK: - Public
    func begin() {
        Task { await self.load() }
    }

    func heard(_ envelope: Envelope) {
        if case let .tell(channel, body) = envelope {
            handle?.heard(channel, body)
            return
        }
        guard case let .ask(id, channel, _) = envelope else { return }
        switch channel {
        case Channels.DeckitRunner.stop.name:
            Task {
                await self.stop()
                self.connection.send(.answer(id: id, value: .null))
            }

        default:
            let error: JSONValue = .object(["message": .string("no channel \(channel)"), "kind": .null])
            connection.send(.failure(id: id, error: error))
        }
    }

    // MARK: - Private
    private func load() async {
        let loaded: JSONValue
        do {
            loaded = try await connection.ask(Channels.DeckitRunner.load.name, .object([:]))
        } catch {
            return log("its load was refused: \(error)")
        }
        guard case let .object(members) = loaded, let run = members["run"],
            case let .object(manifest)? = members["manifest"], case let .string(id)? = manifest["id"]
        else { return log("its load answered no run") }
        self.run = run
        let api: String = if case let .string(api)? = manifest["api"] { api } else { "" }
        guard Int(api.prefix { $0 != "." }) == Self.major else {
            return notStarted("it needs api \(api), this kit speaks \(Self.major)")
        }
        tell(Channels.DeckitRunner.described, ["run": run, "summary": .object([:]), "lifecycles": .number(1)])
        guard stopping == nil else { return }
        let name: String = if case let .string(name)? = manifest["name"] { name } else { id }
        let handle = DeckitHandle(id: id, name: name, connection: connection, run: run)
        let instance = type.init()
        self.handle = handle
        self.instance = instance
        do {
            try await instance.start(handle, Frameworks())
        } catch {
            return notStarted("its start threw: \(error)")
        }
        guard stopping == nil else { return }
        let contributions: JSONValue = .object(["exportedIn": .object([:]), "awaits": .object([:])])
        let summary: JSONValue = .object(["exports": .bool(false)])
        tell(Channels.DeckitRunner.started, ["run": run, "contributions": contributions, "summary": summary])
    }

    private func stop() async {
        let stopping = stopping ?? Task {
            await self.instance?.stop()
            self.handle?.cut()
        }
        self.stopping = stopping
        await stopping.value
    }

    private func notStarted(_ problem: String) {
        fail(problem)
        guard let run else { return }
        let last = failures.last ?? "it did not start"
        tell(Channels.DeckitRunner.notStarted, ["run": run, "problem": .string(last)])
    }

    private func fail(_ problem: String) {
        log(problem)
        failures.append(problem)
        guard let run else { return }
        tell(Channels.DeckitRunner.problem, ["run": run, "problem": .string(problem)])
    }

    private func tell(_ channel: Channel, _ body: [JSONName: JSONValue]) {
        connection.send(.tell(channel: channel.name, body: .object(body)))
    }
}
