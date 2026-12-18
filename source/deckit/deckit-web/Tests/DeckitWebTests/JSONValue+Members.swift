//
//  JSONValue+Members.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/19/26.
//

import Deck

extension JSONValue {
    var members: [JSONName: JSONValue]? {
        if case let .object(members) = self { return members }
        return nil
    }

    var items: [JSONValue]? {
        if case let .array(items) = self { return items }
        return nil
    }

    var number: Int? {
        if case let .number(number) = self { return Int(number) }
        return nil
    }

    var channel: String? {
        if case let .string(name) = members?["channel"] { return name }
        return nil
    }

    var payload: [JSONName: JSONValue] {
        members?["payload"]?.members ?? [:]
    }
}
