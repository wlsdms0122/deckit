//
//  Value.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// What crosses between a module and the app: JSON's kinds.
public enum Value: Equatable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([Value])
    case object([String: Value])

    // MARK: - Property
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

    // MARK: - Public
    // MARK: - Private
}
