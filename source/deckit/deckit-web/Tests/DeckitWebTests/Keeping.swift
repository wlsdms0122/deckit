//
//  Keeping.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/19/26.
//

import Deck
@testable import DeckitWeb

// What the web engine keeps, in memory.
@MainActor
final class Keeping: WebKeeping {
    var values: [String: JSONValue] = [:]

    func read(_ key: String) -> JSONValue? {
        values[key]
    }

    func write(_ key: String, _ value: JSONValue) {
        values[key] = value
    }
}
