//
//  ModPage.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitSystem

// A mod's page as a test stands it in: the test asks main through it, as the page's script would.
@MainActor
final class ModPage: Page {
    // MARK: - Property
    weak var listener: (any PageListener)?
    var isGone = false

    // MARK: - Initializer
    init() {}

    // MARK: - Lifecycle
    func load() {}

    func tell(_ message: JSONValue) {}

    func close() {
        isGone = true
    }

    // MARK: - Public
    // What main answers `channel` asked with `payload`, `sync` or not: `.object(["value": ...])` or
    // `.object(["error": ...])`.
    func ask(_ channel: String, _ payload: JSONValue = .object([:]), sync: Bool = false) async -> JSONValue {
        await listener?.page(self, asked: .object(["channel": .string(channel), "payload": payload]), sync: sync)
            ?? .null
    }

    // MARK: - Private
}
