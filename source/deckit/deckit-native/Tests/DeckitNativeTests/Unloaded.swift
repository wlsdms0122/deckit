//
//  Unloaded.swift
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

@MainActor
final class Unloaded: Page {
    weak var listener: (any PageListener)?
    var isGone = false

    func load() {}
    func tell(_ message: JSONValue) {}
    func close() {
        isGone = true
    }
}
