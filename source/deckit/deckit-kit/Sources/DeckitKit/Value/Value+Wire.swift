//
//  Value+Wire.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// A value on a connection's wire, `{ value, references }`, as a page's end reads and writes it: its JSON, a function left
// out of an object and none in an array, and `[path, number]` for each function, a path of keys and indexes.
extension Value {
    // MARK: - Public
    // It on the wire, each function numbered by `numberOf`, the members of an object in the order of their keys. It
    // throws for a number that is not finite.
    func described(_ numberOf: (Function) throws -> Int) throws -> JSONValue {
        var references: [JSONValue] = []
        func walk(_ value: Value, _ path: [JSONValue]) throws -> JSONValue? {
            switch value {
            case let .function(function):
                references.append(.array([.array(path), .number(Double(try numberOf(function)))]))
                return nil

            case let .number(number) where !number.isFinite:
                let named = path.isEmpty ? "it" : path.map { "\(Value($0).key)" }.joined(separator: ".")
                throw DeckitError("\(named) is \(number), which JSON does not hold")

            case let .array(values):
                return .array(try values.enumerated().map { try walk($1, path + [.number(Double($0))]) ?? .null })

            case let .object(members):
                var out: [JSONName: JSONValue] = [:]
                for (key, member) in members.sorted(by: { $0.key < $1.key }) {
                    if let copied = try walk(member, path + [.string(key)]) { out[JSONName(key)] = copied }
                }
                return .object(out)

            default:
                return value.json
            }
        }
        let value = try walk(self, []) ?? .null
        return .object(["value": value, "references": .array(references)])
    }

    // The value `described` holds, each function the one `referenceOf` answers for its number; where a path goes
    // through what is not an object or an array, an object takes its place.
    static func materialized(_ described: JSONValue, _ referenceOf: (Int) -> Function) -> Value {
        guard case let .object(members) = described else { return Value(described) }
        var out = Value(members["value"] ?? .null)
        guard case let .array(references)? = members["references"] else { return out }
        for case let .array(pair) in references {
            guard pair.count == 2, case let .array(path) = pair[0], case let .number(number) = pair[1] else { continue }
            out = out.setting(path[...], .function(referenceOf(Int(number))))
        }
        return out
    }

    // MARK: - Private
    private var key: String {
        switch self {
        case let .string(key): key
        case let .number(index): String(Int(index))
        default: ""
        }
    }

    private func setting(_ path: ArraySlice<JSONValue>, _ function: Value) -> Value {
        guard let first = path.first else { return function }
        let rest = path.dropFirst()
        if case var .array(values) = self, case let .number(index) = first, values.indices.contains(Int(index)) {
            values[Int(index)] = values[Int(index)].setting(rest, function)
            return .array(values)
        }
        var members: [String: Value] = if case let .object(members) = self { members } else { [:] }
        let key = Value(first).key
        members[key] = (members[key] ?? .object([:])).setting(rest, function)
        return .object(members)
    }
}
