//
//  Channel+Problem.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

extension Channel {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    // Why `payload` is not what the channel carries, or nil: an object holding only its fields, each of its kind, none
    // absent but an optional one.
    func problem(of payload: JSONValue) -> String? {
        guard let members = payload.members else { return "\(name) carries an object, not \(payload.kind)" }
        let named = Set(fields.map(\.name))
        if !named.contains(Field.rest), let extra = members.keys.first(where: { key in !named.contains(key.text) }) {
            return "\(name) has no field \(extra.text)"
        }
        for field in fields where field.name != Field.rest {
            guard let value = members[JSONName(field.name)], value != .null else {
                if field.optional { continue }
                return "\(name) needs \(field.name)"
            }
            if !holds(value, as: field.kind) { return "\(name)'s \(field.name) is \(value.kind), not \(field.kind.rawValue)" }
        }

        return nil
    }

    // The permission the channel's guard holds a call with `payload` to, nil for none.
    func permission(for payload: JSONValue) -> String? {
        switch self.guard {
        case let .permission(id):
            id

        case let .picker(picker):
            picker.permission(of: payload.members?[JSONName(picker.field)]?.text)

        case .anyPage, .modPage, nil:
            nil
        }
    }

    // MARK: - Private
    // An integer is a whole number a number holds exactly.
    private func holds(_ value: JSONValue, as kind: Field.Kind) -> Bool {
        switch kind {
        case .any:
            true

        case .integer:
            value.number.map { number in
                number.rounded() == number && abs(number) <= 9_007_199_254_740_991
            } ?? false

        default:
            value.kind == kind.rawValue
        }
    }
}
