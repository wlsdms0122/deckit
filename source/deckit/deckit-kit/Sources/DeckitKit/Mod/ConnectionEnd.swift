//
//  ConnectionEnd.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// The mod's end of one connection, as a page's end keeps it: the functions it handed over by number, each with how
// many times the other end holds it, and the references it was handed by number, each with how many times it was
// handed in. A reference calls the other end and answers what that answers, refused at `call` with the kind the
// function threw, ENDED once the connection has ended or the function is let go, and INVALID_ARGUMENT for what it is
// called with that does not cross. One the mod holds no more is let go on the other end.
@MainActor
final class ConnectionEnd {
    // MARK: - Property
    let id: Int
    let name: String
    // Whether the mod is the end that depends on `name`.
    let dependent: Bool
    // The exports it reaches, where the mod depends on it.
    var exports: Value = .null
    // What each `onConnect` answered for it.
    var cleanups: [@MainActor () -> Void] = []
    private(set) var isOpen = true

    private let connection: Connection
    private let run: JSONValue
    private var numbers: [ObjectIdentifier: Int] = [:]
    private var given: [Int: (function: Function, count: Int)] = [:]
    private var next = 0
    private var held: [Int: (reference: Weak, count: Int)] = [:]

    // MARK: - Initializer
    init(id: Int, name: String, dependent: Bool, connection: Connection, run: JSONValue) {
        self.id = id
        self.name = name
        self.dependent = dependent
        self.connection = connection
        self.run = run
    }

    // MARK: - Public
    // `value` on the wire, each function it holds numbered: one function is one number. A function the mod was handed
    // is not handed on, and what does not cross hands none of them over.
    func describe(_ value: Value) throws -> JSONValue {
        var counted: [Int] = []
        do {
            return try value.described { function in
                guard !function.isReference else {
                    throw DeckitError("a function another mod handed over is not handed on: hand a function of its own")
                }
                let key = ObjectIdentifier(function)
                let number = numbers[key] ?? {
                    next += 1
                    numbers[key] = next
                    given[next] = (function, 0)
                    return next
                }()
                given[number]?.count += 1
                counted.append(number)
                return number
            }
        } catch {
            for number in counted { letGo(number, 1) }
            throw error
        }
    }

    // What `json` holds, each number a reference to the other end's function.
    func materialize(_ json: JSONValue) -> Value {
        Value.materialized(json) { number in reference(number) }
    }

    // The other end calls the function `number` with `args`: `{ returned }`, or `{ thrown }` with the kind it threw,
    // REFUSED for none or one that is not a kind.
    func called(_ number: Int, _ args: JSONValue) async throws -> JSONValue {
        guard let function = given[number]?.function else {
            throw DeckitError.call("ENDED", "that function was let go")
        }
        do {
            let read: [Value] = if case let .array(read) = materialize(args) { read } else { [] }
            let returned = try await function.call(read)
            return .object(["returned": try describe(returned)])
        } catch {
            let kind = (error as? DeckitError)?.kind.flatMap { kind in Self.isKind(kind) ? kind : nil } ?? "REFUSED"
            let thrown: JSONValue = .object([
                "stage": .string("call"),
                "kind": .string(kind),
                "message": .string(String(describing: error))
            ])
            return .object(["thrown": thrown])
        }
    }

    // The other end holds `number` `count` times fewer: at none, the mod lets go of its function.
    func letGo(_ number: Int, _ count: Int) {
        guard let one = given[number] else { return }
        guard one.count - count <= 0 else {
            given[number]?.count -= count
            return
        }
        given[number] = nil
        numbers[ObjectIdentifier(one.function)] = nil
    }

    // The connection has ended: its tables go, and its references are refused ENDED.
    func end() {
        isOpen = false
        given = [:]
        numbers = [:]
        held = [:]
    }

    // MARK: - Private
    private static func isKind(_ kind: String) -> Bool {
        kind.first?.isUppercase == true && kind.allSatisfy { $0 == "_" || ("A"..."Z").contains($0) }
    }

    // The function that calls the other end's `number`: one for each number while the mod holds it.
    private func reference(_ number: Int) -> Function {
        let count = held[number]?.count ?? 0
        if let kept = held[number]?.reference.function {
            held[number]?.count += 1
            return kept
        }
        let reference = Function(reference: { [weak self] args in
            guard let self else { throw DeckitError.call("ENDED", "the connection has ended") }
            return try await self.call(number, args)
        }, released: { [weak self] in
            let end = self
            Task { @MainActor in end?.released(number) }
        })
        // A reference let go but not yet released hands its count to the one that takes its number.
        held[number] = (Weak(reference), count + 1)
        return reference
    }

    private func call(_ number: Int, _ args: [Value]) async throws -> Value {
        guard isOpen else { throw DeckitError.call("ENDED", "the connection has ended") }
        let described: JSONValue
        do {
            described = try describe(.array(args))
        } catch {
            throw DeckitError.call("INVALID_ARGUMENT", String(describing: error))
        }
        let answer = try await connection.ask(Channels.DeckitConnection.call.name, .object([
            "run": run,
            "connection": .number(Double(id)),
            "number": .number(Double(number)),
            "args": described
        ]))
        guard case let .object(members) = answer else { return .null }
        if let thrown = members["thrown"] { throw Connection.error(thrown) }
        return materialize(members["returned"] ?? .null)
    }

    private func released(_ number: Int) {
        guard isOpen, let one = held[number], one.reference.function == nil else { return }
        held[number] = nil
        connection.send(.tell(channel: Channels.DeckitConnection.release.name, body: .object([
            "run": run,
            "connection": .number(Double(id)),
            "number": .number(Double(number)),
            "count": .number(Double(one.count))
        ])))
    }
}

// A reference held without keeping it.
private struct Weak {
    weak var function: Function?

    init(_ function: Function) {
        self.function = function
    }
}
