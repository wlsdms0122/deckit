//
//  Value.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// What crosses between a mod or a module and the app: JSON's kinds, and on a connection a function.
public enum Value: Equatable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([Value])
    case object([String: Value])
    case function(Function)

    // MARK: - Property
    // Its JSON, a function none.
    public var json: JSONValue {
        switch self {
        case .null:
            .null

        case let .bool(bool):
            .bool(bool)

        case let .number(number):
            .number(number)

        case let .string(string):
            .string(string)

        case let .array(values):
            .array(values.map(\.json))

        case let .object(members):
            .object(Dictionary(uniqueKeysWithValues: members.map { (JSONName($0.key), $0.value.json) }))

        case .function:
            .null
        }
    }

    // MARK: - Initializer
    public init(_ json: JSONValue) {
        switch json {
        case .null:
            self = .null

        case let .bool(bool):
            self = .bool(bool)

        case let .number(number):
            self = .number(number)

        case let .string(string):
            self = .string(string)

        case let .array(values):
            self = .array(values.map(Value.init))

        case let .object(members):
            self = .object(Dictionary(uniqueKeysWithValues: members.map { ($0.key.text, Value($0.value)) }))
        }
    }

    // Its text, its number, none where it is of another kind.
    public var string: String? {
        guard case let .string(string) = self else { return nil }
        return string
    }

    public var number: Double? {
        guard case let .number(number) = self else { return nil }
        return number
    }

    // MARK: - Public
    // Its member `name`, none where it is no object or has no such member.
    public func member(_ name: String) -> Value? {
        guard case let .object(members) = self else { return nil }
        return members[name]
    }

    // Why it is no value to hand over where values alone go, or nil: it is none, or holds a number that is not finite
    // or a function.
    var problem: String? {
        self == .null ? "it is none" : inner
    }

    // MARK: - Private
    private var inner: String? {
        switch self {
        case let .number(number):
            number.isFinite ? nil : "\(number) is not a finite number"

        case let .array(values):
            values.lazy.compactMap(\.inner).first

        case let .object(members):
            members.values.lazy.compactMap(\.inner).first

        case .function:
            "a function is not a value"

        default:
            nil
        }
    }
}
