//
//  JSONValue+Any.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

extension JSONValue {
    // The value written as a literal of strings, numbers, booleans, arrays, dictionaries and NSNull for null.
    static func of(_ any: Any) -> JSONValue {
        switch any {
        case let text as String: .string(text)
        case let number as Int: .number(Double(number))
        case let number as Double: .number(number)
        case let flag as Bool: .bool(flag)
        case let values as [Any]: .array(values.map(of))
        case let members as [String: Any]:
            .object(Dictionary(uniqueKeysWithValues: members.map { (JSONName($0.key), of($0.value)) }))
        default: .null
        }
    }
}
