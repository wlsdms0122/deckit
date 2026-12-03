//
//  DeckitHandle.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// The deckit handle of one lifecycle, cut as it ends: each request a message on the channel a page's runner sends for
// the same member. A request of a cut handle throws.
@MainActor
public final class DeckitHandle {
    // MARK: - Property
    public let id: String
    public let name: String

    private let connection: Connection
    private let run: JSONValue
    private var isCut = false

    // MARK: - Initializer
    init(id: String, name: String, connection: Connection, run: JSONValue) {
        self.id = id
        self.name = name
        self.connection = connection
        self.run = run
    }

    // MARK: - Public
    // Ends the mod's own run: answered once its end is asked.
    public func quit() async throws {
        _ = try await ask(Channels.DeckitRunner.quit, ["run": run])
    }

    // MARK: - Internal
    func cut() {
        isCut = true
    }

    func ask(_ channel: Channel, _ body: [JSONName: JSONValue]) async throws -> JSONValue {
        guard !isCut else { throw ModuleError(kind: "ENDED", "the handle's lifecycle has ended") }
        return try await connection.ask(channel.name, .object(body))
    }

    func tell(_ channel: Channel, _ body: [JSONName: JSONValue]) throws {
        guard !isCut else { throw ModuleError(kind: "ENDED", "the handle's lifecycle has ended") }
        connection.send(.tell(channel: channel.name, body: .object(body)))
    }

    // MARK: - Private
}
