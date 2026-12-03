//
//  StandIn.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitSystem

// A page that stands for a web mod's, speaking a page's messages: it asks what it runs, says it started with its
// exports for those that reach it by id opened in lifecycle 0 and begins that lifecycle, answers a connect with
// `exports` and its end when asked, keeps what main tells it, and asks and tells what the test says.
@MainActor
final class StandIn: Page {
    // MARK: - Property
    weak var listener: (any PageListener)?
    var isGone = false
    private(set) var run: JSONValue = .null
    private(set) var isBegun = false
    private(set) var messages: [JSONValue] = []
    private let own: String
    private let exports: JSONValue

    // MARK: - Initializer
    // `own` is the id the page's mod is reached by.
    init(own: String, exports: JSONValue) {
        self.own = own
        self.exports = exports
    }

    // MARK: - Lifecycle
    func load() {
        Task {
            run = await ask("deckit-shell:mod-load", sync: true).members?["value"]?.members?["run"] ?? .null
            tell("deckit-shell:mod-started", .object([
                "run": run,
                "contributions": .object(["exportedIn": .object([JSONName(own): .number(0)]), "awaits": .object([:])]),
                "summary": .object([:])
            ]))
            _ = await ask("deckit-shell:connection-begin", .object(["run": run, "lifecycle": .number(0)]))
            isBegun = true
        }
    }

    func tell(_ message: JSONValue) {
        messages.append(message)
        guard let members = message.members, let id = members["id"] else { return }
        let value: JSONValue = switch members["channel"]?.text {
        case "deckit-shell:connection-connect": .object(["value": exports, "references": .array([])])
        default: .null
        }
        listener?.page(self, told: .object(["channel": members["channel"] ?? .null, "id": id, "value": value]))
    }

    func close() {
        isGone = true
        listener?.page(self, ended: .destroyed)
    }

    // MARK: - Public
    func tell(_ channel: String, _ payload: JSONValue) {
        listener?.page(self, told: .object(["channel": .string(channel), "payload": payload]))
    }

    func ask(_ channel: String, _ payload: JSONValue = .object([:]), sync: Bool = false) async -> JSONValue {
        await listener?.page(self, asked: .object(["channel": .string(channel), "payload": payload]), sync: sync)
            ?? .null
    }

    // What main told the page on `channel`, once it has told it `count` times.
    func told(_ channel: String, count: Int = 1) async throws -> [JSONValue] {
        func payloads() -> [JSONValue] {
            messages.filter { $0.members?["channel"]?.text == channel }.map { $0.members?["payload"] ?? .null }
        }
        for _ in 0..<500 where payloads().count < count {
            try await Task.sleep(for: .milliseconds(10))
        }
        return payloads()
    }

    // MARK: - Private
}

extension JSONValue {
    var members: [JSONName: JSONValue]? {
        guard case let .object(members) = self else { return nil }
        return members
    }

    var items: [JSONValue]? {
        guard case let .array(items) = self else { return nil }
        return items
    }

    var text: String? {
        guard case let .string(text) = self else { return nil }
        return text
    }
}
