//
//  Events.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// What a handle holds of events, as `events`. `emit` sends one of the mod's own, which listeners hear named after it,
// refused INVALID_ARGUMENT for args that are no values, then as the app refuses it; `on` hears a name until its off or
// until the handle is cut, refused INVALID_ARGUMENT for a name that is no `<mod id>:<event name>`. The app is told
// the names heard as they change.
@MainActor
public final class Events {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private var listeners: [String: [(id: Int, listener: @MainActor ([Value]) -> Void)]] = [:]
    private var next = 0

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Public
    public func emit(_ name: String, _ args: [Value] = []) async throws {
        if let problem = Value.array(args).problem {
            throw DeckitError.call("INVALID_ARGUMENT", "deckit.events.emit(\"\(name)\"): \(problem)")
        }
        _ = try await handle.ask(
            Channels.DeckitEvent.emit,
            ["run": handle.run, "name": .string(name), "args": .array(args.map(\.json))]
        )
    }

    public func on(_ named: String, _ listener: @escaping @MainActor ([Value]) -> Void) throws -> Off {
        guard let at = named.firstIndex(of: ":"), at != named.startIndex, named.index(after: at) != named.endIndex
        else { throw DeckitError.call("INVALID_ARGUMENT", "deckit.events.on() takes \"<mod id>:<event name>\"") }
        next += 1
        let id = next
        let isNew = listeners[named] == nil
        listeners[named, default: []].append((id, listener))
        if isNew { try listen() }

        return Off { [weak self] in self?.off(named, id) }
    }

    // MARK: - Internal
    func deliver(_ name: String, _ args: [Value]) {
        for (_, listener) in listeners[name] ?? [] {
            listener(args)
        }
    }

    func cut() {
        guard !listeners.isEmpty else { return }
        listeners = [:]
        try? listen()
    }

    // MARK: - Private
    private func off(_ named: String, _ id: Int) {
        guard let heard = listeners[named] else { return }
        let left = heard.filter { $0.id != id }
        listeners[named] = left.isEmpty ? nil : left
        if left.isEmpty { try? listen() }
    }

    private func listen() throws {
        let names = listeners.keys.sorted().map(JSONValue.string)
        try handle.tell(Channels.DeckitEvent.listen, ["run": handle.run, "names": .array(names)])
    }
}

// What ends a listener: called once, it removes it; again, it does nothing.
@MainActor
public struct Off {
    // MARK: - Property
    private let off: @MainActor () -> Void

    // MARK: - Initializer
    init(_ off: @escaping @MainActor () -> Void) {
        self.off = off
    }

    // MARK: - Public
    public func callAsFunction() {
        off()
    }

    // MARK: - Private
}
