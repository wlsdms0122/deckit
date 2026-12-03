//
//  JSONValue+Reading.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

extension JSONValue {
    // MARK: - Property
    var text: String? {
        guard case let .string(text) = self else { return nil }
        return text
    }

    var number: Double? {
        guard case let .number(number) = self else { return nil }
        return number
    }

    var items: [JSONValue]? {
        guard case let .array(items) = self else { return nil }
        return items
    }

    var members: [JSONName: JSONValue]? {
        guard case let .object(members) = self else { return nil }
        return members
    }

    // The kind a channel's field names it by: `null`, `boolean`, `number`, `string`, `array` or `object`.
    var kind: String {
        switch self {
        case .null:
            "null"

        case .bool:
            "boolean"

        case .number:
            "number"

        case .string:
            "string"

        case .array:
            "array"

        case .object:
            "object"
        }
    }

    // MARK: - Initializer
    // What `value` encodes to.
    init(encoding value: some Encodable) throws {
        try self.init(data: JSONEncoder().encode(value))
    }

    // MARK: - Public
    // MARK: - Private
}
