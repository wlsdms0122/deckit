//
//  ShellSeats.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Deck
import DeckitWire

// `shell.seats`, who sits at the shell, each member refused without deckit.seats as a page is. No member says which
// seat a press came from.
@MainActor
public final class ShellSeats {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private var listeners: [() -> Void] = []
    private var isWatched = false

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Lifecycle
    // `seats-changed`: who sits changed, each listener told, answered with nothing.
    func asked(_ channel: String, _ body: JSONValue) -> JSONValue? {
        guard channel == Channels.ShellSeats.changed.name else { return nil }
        for listener in listeners { listener() }
        return .null
    }

    // What it heard, let go as the lifecycle ends.
    func end() {
        listeners = []
    }

    // MARK: - Public
    // Who sits, in the order they sat.
    public func list() async throws -> [ShellSeat] {
        let answer = try await handle.ask(Channels.ShellSeats.read, [:])
        guard case let .object(members) = answer, case let .array(seats)? = members["seats"] else {
            throw DeckitError.call("FAILED", "seats-read answered no seats")
        }
        return seats.compactMap(Self.seat)
    }

    // The host window shows the view of the seat `seat`, or its own seat's again with nil: whether it shows that
    // seat's now.
    public func follow(_ seat: String?) async throws -> Bool {
        let answer = try await handle.ask(Channels.ShellSeats.follow, ["seat": seat.map(JSONValue.string) ?? .null])
        return answer == .bool(true)
    }

    // `listener` hears each change of who sits, with nothing said of it, until the lifecycle ends.
    public func watch(_ listener: @escaping () -> Void) async throws {
        if !isWatched {
            _ = try await handle.ask(Channels.ShellSeats.watch, [:])
            isWatched = true
        }
        listeners.append(listener)
    }

    // MARK: - Private
    private static func seat(_ value: JSONValue) -> ShellSeat? {
        guard case let .object(members) = value, case let .string(id)? = members["id"],
            case let .string(name)? = members["name"], case let .string(colour)? = members["colour"]
        else { return nil }
        return ShellSeat(
            id: id,
            name: name,
            colour: colour,
            idle: members["idle"] == .bool(true),
            following: members["following"] == .bool(true)
        )
    }
}
