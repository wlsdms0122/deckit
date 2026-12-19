//
//  Embedder.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/19/26.
//

import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitWeb

// A mod's page that keeps what main tells it; the test speaks for it through its listener.
@MainActor
final class Embedder: Page {
    // MARK: - Property
    weak var listener: (any PageListener)?
    var isGone = false
    private(set) var told: [JSONValue] = []

    // MARK: - Initializer
    init(listener: any PageListener) {
        self.listener = listener
    }

    // MARK: - Lifecycle
    func load() {}

    func tell(_ message: JSONValue) {
        told.append(message)
    }

    func close() {
        isGone = true
        listener?.page(self, ended: .destroyed)
    }

    // MARK: - Public
    func tell(_ channel: String, _ payload: [JSONName: JSONValue]) {
        listener?.page(self, told: .object(["channel": .string(channel), "payload": .object(payload)]))
    }

    func ask(_ channel: String, _ payload: [JSONName: JSONValue]) async -> JSONValue {
        let message = JSONValue.object(["channel": .string(channel), "payload": .object(payload)])
        return await listener?.page(self, asked: message, sync: false) ?? .null
    }

    // What main told the page on `channel`, in order.
    func heard(on channel: Channel) -> [[JSONName: JSONValue]] {
        told.filter { message in message.channel == channel.name }.map(\.payload)
    }

    // The `count`th question main asked of the page, waited for 10 s at most.
    func asked(_ count: Int) async throws -> [JSONName: JSONValue] {
        try await heard(on: Channels.WebEngine.asking, count)
    }

    // The `count`th message main told the page on `channel` once `holds` holds of it, waited for 10 s at most.
    func heard(
        on channel: Channel,
        _ count: Int,
        _ holds: ([JSONName: JSONValue]) -> Bool = { _ in true }
    ) async throws -> [JSONName: JSONValue] {
        for _ in 0..<500 {
            let heard = heard(on: channel).filter(holds)
            if heard.count >= count { return heard[count - 1] }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw Unheard(channel: channel.name)
    }

    // The state last told of the web page `id` once `holds` holds of it, waited for 10 s at most.
    func state(of id: Int, _ holds: ([JSONName: JSONValue]) -> Bool) async throws -> [JSONName: JSONValue] {
        for _ in 0..<500 {
            let last = told.last { message in
                message.channel == Channels.WebEngine.changed.name && message.payload["id"] == .number(Double(id))
            }
            if let state = last?.payload["state"]?.members, holds(state) { return state }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw Unheard(channel: "\(Channels.WebEngine.changed.name) of \(id)")
    }
}
