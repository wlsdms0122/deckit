//
//  Main.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import Foundation
import Testing
import Deck
import DeckitSystem
@testable import DeckitWeb

// What main answers a page, as deckit-shell's main sides would, for one mod with no layers, granted nothing.
@MainActor
final class Main: PageListener {
    struct Arrival {
        let carrier: String
        let channel: String
        let body: [JSONName: JSONValue]
    }

    let source: String
    private(set) var told: [Arrival] = []
    private(set) var asked: [Arrival] = []
    private(set) var opened: [String] = []

    init(source: String) {
        self.source = source
    }

    func page(_ page: any Page, told message: JSONValue) {
        told.append(Self.arrival(message, on: "async"))
    }

    func page(_ page: any Page, ended ending: PageEnding) {}

    func page(_ page: any Page, asked message: JSONValue, sync: Bool) async -> JSONValue {
        let arrival = Self.arrival(message, on: sync ? "sync" : "async")
        asked.append(arrival)
        switch arrival.channel {
        case "deckit-shell:page-setup":
            return .object(["value": .object(["layers": .array([])])])

        case "deckit-shell:mod-load":
            let manifest: JSONValue = .object([
                "id": .string("mod-b"), "version": .string("1.0.0"), "api": .string("1.0.0"),
                "main": .string("main.js"), "fields": .object([:])
            ])
            return .object(["value": .object([
                "manifest": manifest, "granted": .array([]), "end": .number(1000), "run": .number(1),
                "source": .string(source)
            ])])

        case "deckit-shell:connection-begin":
            return .object(["value": .array([])])

        case "deckit-shell:open":
            if case let .object(payload)? = arrival.body["payload"], case let .string(url)? = payload["url"] {
                opened.append(url)
            }
            return .object(["value": .null])

        default:
            return .object(["error": .object(["message": .string("no \(arrival.channel)")])])
        }
    }

    private static func arrival(_ body: JSONValue, on carrier: String) -> Arrival {
        guard case let .object(members) = body else { return Arrival(carrier: carrier, channel: "", body: [:]) }
        guard case let .string(channel)? = members["channel"] else {
            return Arrival(carrier: carrier, channel: "", body: members)
        }
        return Arrival(carrier: carrier, channel: channel, body: members)
    }
}
