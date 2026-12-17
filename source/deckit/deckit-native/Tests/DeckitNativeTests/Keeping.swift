//
//  Keeping.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Network
import Testing
import Deck
import Deckit
import DeckitSystem
import DeckitWire
@testable import DeckitWeb
@testable import DeckitNative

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
