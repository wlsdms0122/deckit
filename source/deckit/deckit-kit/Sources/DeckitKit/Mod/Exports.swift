//
//  Exports.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// `deckit.exports`: the exports the mod opens by name, an interface its manifest provides or its own id, each once,
// registered in `start` alone. A registration refused is told against the run, as a page's is.
@MainActor
public final class Exports {
    // What a connection's `connect` is called with: the dependent's name, and its mod id and permissions as the core
    // holds them.
    public struct Connection: Sendable {
        public struct Mod: Sendable {
            public let name: String
        }

        public struct Credential: Sendable {
            public let mod: String
            public let permissions: [String]
        }

        public let mod: Mod
        public let credential: Credential

        // A mod as the app describes one: `{ mod: { name }, credential: { mod, permissions } }`.
        init(_ described: [JSONName: JSONValue]) {
            let text = { (value: JSONValue?) -> String? in if case let .string(text)? = value { text } else { nil } }
            let mod: [JSONName: JSONValue] = if case let .object(mod)? = described["mod"] { mod } else { [:] }
            let credential: [JSONName: JSONValue] = if case let .object(credential)? = described["credential"] {
                credential
            } else {
                [:]
            }
            let permissions: [String] = if case let .array(all)? = credential["permissions"] {
                all.compactMap(text)
            } else {
                []
            }
            self.mod = Mod(name: text(mod["name"]) ?? "")
            self.credential = Credential(mod: text(credential["mod"]) ?? "", permissions: permissions)
        }
    }

    // What `contributions` answers each of: the declaring mod's name and credential, and the entry it declared.
    public struct Contribution {
        public let mod: Connection.Mod
        public let credential: Connection.Credential
        public let entry: Value
    }

    // MARK: - Property
    weak var handle: DeckitHandle?
    private let id: String
    private let provides: Set<String>
    private let fail: @MainActor (String) -> Void
    private var registered: [String: Ends.Export] = [:]
    private var isOpen = true

    // MARK: - Initializer
    init(id: String, provides: Set<String>, fail: @escaping @MainActor (String) -> Void) {
        self.id = id
        self.provides = provides
        self.fail = fail
    }

    // MARK: - Public
    // Opens the exports of `interface`, the mod's own id where nil: `connect` makes them for each connection, and
    // `disconnect` hears one end while the lifecycle lasts.
    public func register(
        _ interface: String? = nil,
        connect: @escaping @MainActor (Connection) throws -> Value,
        disconnect: (@MainActor (Connection) -> Void)? = nil
    ) {
        let label = "deckit.exports.register()"
        guard isOpen else { return fail("\(label) is called in start(), and start() has ended") }
        let named = interface ?? id
        let own = named == id
        guard own || provides.contains(named) else {
            return fail("\(label) takes an interface the manifest provides, and \(named) is not one")
        }
        guard registered[named] == nil else {
            return fail("\(label) is called once for each name, and \(own ? "its own id" : named) has its exports")
        }
        registered[named] = Ends.Export(connect: connect, disconnect: disconnect)
    }

    // What mods declare to `interface`, an interface the mod owns now; refused NOT_OWNER once it does not, and as the
    // app refuses it.
    public func contributions(_ interface: String) async throws -> [Contribution] {
        guard let handle else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        let asked: [JSONName: JSONValue] = ["interface": .string(interface)]
        let declared = try await handle.ask(Channels.DeckitContribution.contributions, asked)
        guard case let .array(declared) = declared else { return [] }
        return declared.compactMap { each in
            guard case let .object(members) = each else { return nil }
            let connection = Connection(members)
            return Contribution(
                mod: connection.mod,
                credential: connection.credential,
                entry: Value(members["entry"] ?? .null)
            )
        }
    }

    // MARK: - Internal
    // What was registered, by name, and no more is taken.
    @discardableResult
    func close() -> [String: Ends.Export] {
        isOpen = false
        return registered
    }
}

// `deckit.dependencies`: the connections the mod depends on, by the interfaces it uses or the mod ids it reaches.
@MainActor
public struct Dependencies {
    // MARK: - Property
    private let ends: Ends

    // MARK: - Initializer
    init(_ ends: Ends) {
        self.ends = ends
    }

    // MARK: - Public
    // `connected` hears the exports of each connection by `named` as it stands, and what it answers is called as the
    // connection ends.
    public func onConnect(
        _ named: String,
        _ connected: @escaping @MainActor (Value) async -> (@MainActor () -> Void)?
    ) -> Off {
        ends.listen(named, connected)
    }

    // `refused` hears each refusal of the interface `named`, the last at once while no connection by it stands.
    public func onRefuse(_ named: String, _ refused: @escaping @MainActor (DeckitError) -> Void) -> Off {
        ends.listenRefusals(named, refused)
    }

    // The exports of the mod `id`, connected for the mod until as many `release`s let it go.
    public func reach(_ id: String) async throws -> Value {
        try await ends.reach(id)
    }

    public func release(_ id: String) async throws {
        try await ends.release(id)
    }
}
