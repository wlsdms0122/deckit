//
//  JSONValue+Member.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

extension JSONValue {
    // MARK: - Property
    var string: String? {
        if case let .string(text) = self { return text }
        return nil
    }

    // The items of an array, or nil.
    var array: [JSONValue]? {
        if case let .array(items) = self { return items }
        return nil
    }

    // A finite number, or nil.
    var finite: Double? {
        if case let .number(number) = self, number.isFinite { return number }
        return nil
    }

    // MARK: - Public
    // The member `name` of an object, or nil where it has none or is no object.
    subscript(_ name: String) -> JSONValue? {
        if case let .object(members) = self { return members[JSONName(name)] }
        return nil
    }
}
