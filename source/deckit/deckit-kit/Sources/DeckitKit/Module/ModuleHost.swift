//
//  ModuleHost.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// What the app asks of the module, answered on its connection: `start` makes the instance once, `call` runs a method,
// `dispose` asks its end. Each is taken in the order it came.
@MainActor
final class ModuleHost {
    // MARK: - Property
    private let type: NativeModule.Type
    private let connection: Connection
    private var module: NativeModule?
    private var methods: [[String]: NativeModule.Method] = [:]

    // MARK: - Initializer
    init(_ type: NativeModule.Type, connection: Connection) {
        self.type = type
        self.connection = connection
    }

    // MARK: - Public
    func heard(_ envelope: Envelope) {
        guard case let .ask(id, channel, body) = envelope else { return }
        switch channel {
        case ModuleChannel.start:
            answer(id) { try self.start(body) }

        case ModuleChannel.call:
            Task { await self.answer(id) { try await self.call(body) } }

        case ModuleChannel.dispose:
            Task {
                await self.module?.dispose()
                self.connection.send(.answer(id: id, value: .null))
            }

        default:
            connection.send(.failure(id: id, error: Self.error(ModuleError("no channel \(channel)"))))
        }
    }

    // MARK: - Private
    private func start(_ body: JSONValue) throws -> JSONValue {
        guard module == nil else { throw ModuleError("the module has started") }
        guard case let .object(members) = body, case let .string(id)? = members["id"],
            case let .string(data)? = members["data"]
        else { throw ModuleError("a start is { id, data }") }
        let made = type.init(ModuleContext(id: id, data: data, connection: connection))
        let named = made.methods
        if named["on"] != nil { throw ModuleError("the module has a method \"on\", which is how its events are heard") }
        module = made
        methods = Dictionary(
            uniqueKeysWithValues: named.map { ($0.key.split(separator: ".").map(String.init), $0.value) }
        )
        let paths = methods.keys.sorted { $0.joined(separator: ".") < $1.joined(separator: ".") }
        return .object(["methods": .array(paths.map { .array($0.map(JSONValue.string)) })])
    }

    private func call(_ body: JSONValue) async throws -> JSONValue {
        guard module != nil else { throw ModuleError(kind: "NOT_STARTED", "the module is not started") }
        guard case let .object(members) = body, case let .array(path)? = members["method"] else {
            throw ModuleError("a call is { method, args }")
        }
        let method = path.map { if case let .string(name) = $0 { name } else { "" } }
        guard let found = methods[method] else { throw ModuleError("no method \(method.joined(separator: "."))") }
        let args: [Value] = if case let .array(args)? = members["args"] { args.map(Value.init) } else { [] }
        return try await found(args).json
    }

    private func answer(_ id: Int, _ body: () throws -> JSONValue) {
        do {
            connection.send(.answer(id: id, value: try body()))
        } catch {
            connection.send(.failure(id: id, error: Self.error(error)))
        }
    }

    private func answer(_ id: Int, _ body: () async throws -> JSONValue) async {
        do {
            connection.send(.answer(id: id, value: try await body()))
        } catch {
            connection.send(.failure(id: id, error: Self.error(error)))
        }
    }

    private static func error(_ error: any Error) -> JSONValue {
        let error = error as? ModuleError ?? ModuleError(String(describing: error))
        return .object(["message": .string(error.message), "kind": error.kind.map(JSONValue.string) ?? .null])
    }
}
