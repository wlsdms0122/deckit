//
//  FakePage.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitSystem

// A page that keeps what main tells it and does what the test says: `loaded` runs as it loads, `told(message)` as main
// tells it, and the test speaks for it through its listener.
@MainActor
final class FakePage: Page {
    // MARK: - Property
    weak var listener: (any PageListener)?
    var isGone = false
    var loaded: (FakePage) -> Void = { _ in }
    var heard: (FakePage, JSONValue) -> Void = { _, _ in }
    private(set) var messages: [JSONValue] = []
    private(set) var loads = 0
    private(set) var closed = false

    // MARK: - Initializer
    init() {}

    // MARK: - Lifecycle
    func load() {
        loads += 1
        loaded(self)
    }

    func tell(_ message: JSONValue) {
        messages.append(message)
        heard(self, message)
    }

    func close() {
        closed = true
        isGone = true
        listener?.page(self, ended: .destroyed)
    }

    // MARK: - Public
    func tell(_ channel: String, _ payload: JSONValue = .object([:])) {
        listener?.page(self, told: .object(["channel": .string(channel), "payload": payload]))
    }

    func ask(_ channel: String, _ payload: JSONValue = .object([:]), sync: Bool = false) async -> JSONValue {
        await listener?.page(self, asked: .object(["channel": .string(channel), "payload": payload]), sync: sync)
            ?? .null
    }

    func answer(_ question: JSONValue, with answer: [JSONName: JSONValue]) {
        guard case let .object(members) = question else { return }
        var message = answer
        message["channel"] = members["channel"]
        message["id"] = members["id"]
        listener?.page(self, told: .object(message))
    }

    // MARK: - Private
}
