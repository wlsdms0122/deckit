//
//  Storage.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// What a handle holds of storage, as `storage`.
@MainActor
public struct Storage {
    // MARK: - Property
    public let records: Records
    public let values: Values

    // MARK: - Initializer
    init(records: Records, values: Values) {
        self.records = records
        self.values = values
    }

    // MARK: - Public
    // MARK: - Private
}

// What must not be lost: JSON by key in the mod's folder, kept by the app. Each is a request; `set` is refused
// INVALID_ARGUMENT for a value that is none, and each as the app refuses it.
@MainActor
public final class Records {
    // MARK: - Property
    private unowned let handle: DeckitHandle

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Public
    // The record of `key`, or `fallback` where none is kept.
    public func get(_ key: String, _ fallback: Value? = nil) async throws -> Value? {
        let value = Value(try await handle.ask(Channels.DeckitRecord.readRecord, ["key": .string(key)]))
        return value == .null ? fallback : value
    }

    public func set(_ key: String, _ value: Value) async throws {
        if let problem = value.problem {
            throw DeckitError.call("INVALID_ARGUMENT", "storage.records.set: \(problem)")
        }
        _ = try await handle.ask(Channels.DeckitRecord.writeRecord, ["key": .string(key), "value": value.json])
    }

    public func remove(_ key: String) async throws {
        _ = try await handle.ask(Channels.DeckitRecord.removeRecord, ["key": .string(key)])
    }

    public func keys() async throws -> [String] {
        let keys = Value(try await handle.ask(Channels.DeckitRecord.recordKeys, [:]))
        guard case let .array(keys) = keys else { return [] }
        return keys.compactMap { if case let .string(key) = $0 { key } else { nil } }
    }

    // MARK: - Private
}

// Small state that costs little to lose: JSON by key, kept by the app for the mod where its pages keep theirs, and
// erased with them. Each is a sync ask; `set` is refused INVALID_ARGUMENT for a value that is none, and each as the app
// refuses it.
@MainActor
public final class Values {
    // MARK: - Property
    private unowned let handle: DeckitHandle

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Public
    // The value under `key`, or `fallback` where none is kept.
    public func get(_ key: String, _ fallback: Value? = nil) async throws -> Value? {
        let value = Value(try await ask("get", key))
        return value == .null ? fallback : value
    }

    public func set(_ key: String, _ value: Value) async throws {
        if let problem = value.problem {
            throw DeckitError.call("INVALID_ARGUMENT", "storage.values.set: \(problem)")
        }
        _ = try await ask("set", key, value.json)
    }

    public func remove(_ key: String) async throws {
        _ = try await ask("remove", key)
    }

    // MARK: - Private
    private func ask(_ member: String, _ key: String, _ value: JSONValue? = nil) async throws -> JSONValue {
        var body: [JSONName: JSONValue] = ["member": .string(member), "key": .string(key)]
        body["value"] = value
        return try await handle.ask(Channels.DeckitRecord.values, body)
    }
}
