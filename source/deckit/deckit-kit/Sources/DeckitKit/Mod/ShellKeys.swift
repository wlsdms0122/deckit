//
//  ShellKeys.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Deck
import DeckitWire

// `shell.keys`, the app's own keys: `list`, `set` and `reset` refused without deckit.shell-keys as a page is, and
// `record`, each key pressed in the mod's windows handed to it, taken from them, until its stop. A recording asked
// again ends the one before it, as the shell ends it.
@MainActor
public final class ShellKeys {
    // MARK: - Property
    private weak var handle: DeckitHandle?
    private var recorders: [Int: (Keystroke) -> Void] = [:] // the id a recording is asked under -> its listener
    private var lastRecording = 0
    private var ended: (() -> Void)? // told as the next recording ends the one now

    // MARK: - Initializer
    init(_ handle: DeckitHandle?) {
        self.handle = handle
    }

    // MARK: - Lifecycle
    // `key-recorded`, `{ id, keystroke }`: the key goes to the recording asked under `id`, if it is not stopped.
    func heard(_ channel: String, _ body: JSONValue) {
        guard channel == Channels.ShellKey.recorded.name, case let .object(members) = body,
            case let .number(id)? = members["id"], let keystroke = Keystroke(members["keystroke"])
        else { return }
        recorders[Int(id)]?(keystroke)
    }

    // What it records, let go as the lifecycle ends.
    func end() {
        recorders = [:]
        ended = nil
    }

    // MARK: - Public
    // Each of the app's keys, in the shell's order.
    public func list() async throws -> [ShellKey] {
        let answer = try await ask(Channels.ShellKey.list, [:])
        guard case let .array(keys) = answer else { return [] }
        return keys.compactMap(ShellKey.init)
    }

    // The key `id` given `keystroke`, or no chord for nil, as the shell keeps it.
    @discardableResult
    public func set(_ id: String, _ keystroke: Keystroke?) async throws -> ShellKey? {
        let answer = try await ask(Channels.ShellKey.set, ["id": .string(id), "keystroke": keystroke?.value ?? .null])
        return ShellKey(answer)
    }

    // The key `id` given its default chord again, as the shell keeps it.
    @discardableResult
    public func reset(_ id: String) async throws -> ShellKey? {
        let answer = try await ask(Channels.ShellKey.reset, ["id": .string(id)])
        return ShellKey(answer)
    }

    // `listener` hears each key pressed in the mod's windows, taken from them, until the `Off` it gives is called, the
    // next recording starts or the lifecycle ends; `ended` is told as the next recording ends it.
    public func record(_ listener: @escaping (Keystroke) -> Void, ended: (() -> Void)? = nil) throws -> Off {
        lastRecording += 1
        let id = lastRecording
        let replaced = recorders.isEmpty ? nil : self.ended
        recorders = [id: listener]
        self.ended = ended
        replaced?()
        try handle?.tell(Channels.ShellKey.record, ["id": .number(Double(id))])
        return Off { [weak self] in
            guard self?.recorders.removeValue(forKey: id) != nil else { return }
            self?.ended = nil
            try? self?.handle?.tell(Channels.ShellKey.stopRecording, ["id": .number(Double(id))])
        }
    }

    // MARK: - Private
    private func ask(_ channel: Channel, _ body: [JSONName: JSONValue]) async throws -> JSONValue {
        guard let handle else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        return try await handle.ask(channel, body)
    }
}
