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
// the same member, refused with its `DeckitError`. A request of a cut handle is refused ENDED.
@MainActor
public final class DeckitHandle {
    // MARK: - Property
    public let id: String
    public let name: String
    public private(set) lazy var storage = Storage(records: Records(self), values: Values(self))
    public private(set) lazy var events = Events(self)
    public let exports: Exports
    public let dependencies: Dependencies

    let run: JSONValue
    private let connection: Connection
    private var isCut = false

    // MARK: - Initializer
    init(id: String, name: String, connection: Connection, run: JSONValue, exports: Exports, ends: Ends) {
        self.id = id
        self.name = name
        self.exports = exports
        self.dependencies = Dependencies(ends)
        self.connection = connection
        self.run = run
    }

    // MARK: - Public
    // Ends the mod's own run: answered once its end is asked.
    public func quit() async throws {
        _ = try await ask(Channels.DeckitRunner.quit, ["run": run])
    }

    // What the app says of itself, as a page's `about()` answers it.
    public func about() async throws -> Value {
        Value(try await ask(Channels.DeckitRuntime.about, [:]))
    }

    // MARK: - Internal
    // Cuts the handle: its listeners go, and the app is told it hears nothing more.
    func cut() {
        events.cut()
        isCut = true
    }

    // An envelope the app told the run: an event goes to its listeners.
    func heard(_ channel: String, _ body: JSONValue) {
        guard !isCut, channel == Channels.DeckitEvent.event.name, case let .object(members) = body,
            case let .string(name)? = members["name"]
        else { return }
        let args: [Value] = if case let .array(args)? = members["args"] { args.map(Value.init) } else { [] }
        events.deliver(name, args)
    }

    func ask(_ channel: Channel, _ body: [JSONName: JSONValue]) async throws -> JSONValue {
        guard !isCut else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        return try await connection.ask(channel.name, .object(body))
    }

    // What the app answers at once, the main actor held until then, as a page's sync ask holds the page.
    func askSync(_ channel: Channel, _ body: [JSONName: JSONValue]) throws -> JSONValue {
        guard !isCut else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        return try connection.askSync(channel.name, .object(body))
    }

    func tell(_ channel: Channel, _ body: [JSONName: JSONValue]) throws {
        guard !isCut else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        connection.send(.tell(channel: channel.name, body: .object(body)))
    }

    // MARK: - Private
}
