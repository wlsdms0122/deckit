//
//  ModPage.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Deck
import DeckitSystem
@testable import DeckitShell

// A mod's page as a test stands it in: the test asks main through it, as the page's script would, and reads what
// main told it. It is laid on a stage as any page is, and lays its own content unless the test says it does not.
@MainActor
final class ModPage: Page, OverlaySurface {
    // MARK: - Property
    weak var listener: (any PageListener)?
    var isGone = false
    var laysContent = true
    private(set) var told: [JSONValue] = []
    let view = NSView()
    var inputRegion: [CGRect]?
    var isClosed: Bool { isGone }

    // MARK: - Initializer
    init() {}

    // MARK: - Lifecycle
    func load() {}

    func tell(_ message: JSONValue) {
        told.append(message)
    }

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
