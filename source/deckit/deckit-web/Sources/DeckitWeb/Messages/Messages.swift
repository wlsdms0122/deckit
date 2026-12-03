//
//  Messages.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import WebKit
import Deck

// What carries what crosses between a page and the app, on the app's side, as deckit-electron/messages carries it:
// `{ channel, body }` as JSON each way. The page tells by posting to the message handler `deckit` in deckit's world
// (posted), asks by a POST to its own origin, answered there as `{ value }`, or with status 500 as `{ error }`
// (requested), a sync ask the same POST the page waits on, and is told by the function its deckit's world keeps under
// `Symbol.for('deckit-electron:told')` (tell). A post and a POST can arrive out of the order they were sent in, so each
// carries its document's `document`, and a POST `after`, how many posts the document sent before it: the POST is
// handed on once those have been.
@MainActor
final class Messages {
    // MARK: - Property
    static let handler = "deckit"
    static let world = WKContentWorld.world(name: "deckit")
    private static let toldSymbol = "deckit-electron:told"

    // What was heard of the page's current document: how many posts, the POSTs that wait on more, and the documents
    // before it, whose posts and POSTs are handed on as they come.
    private struct Order {
        var document: String
        var heard = 0
        var waiting: [(after: Int, ask: () -> Void)] = []
        var retired: Set<String> = []
    }

    // `told(channel, body)` hears each post, `asked(channel, body)` each POST, its answer or what it throws going back.
    var told: @MainActor (String, JSONValue) -> Void = { _, _ in }
    var asked: @MainActor (String, JSONValue) async throws -> JSONValue = { _, _ in .null }
    private var order: Order?

    // MARK: - Initializer

    // MARK: - Public
    // A post's text.
    func posted(_ text: String) {
        guard let sent = try? JSONValue(data: Data(text.utf8)), case let .object(members) = sent else { return }
        let held = orderOf(Self.string(members["document"]))
        defer {
            if held {
                order?.heard += 1
                release()
            }
        }
        told(Self.string(members["channel"]), members["body"] ?? .null)
    }

    // A POST's body, answered through `reply(status, body)`.
    func requested(_ body: Data, reply: @escaping @MainActor (Int, Data) -> Void) {
        let sent = (try? JSONValue(data: body)).flatMap { value -> [JSONName: JSONValue]? in
            guard case let .object(members) = value else { return nil }
            return members
        } ?? [:]
        let channel = Self.string(sent["channel"])
        let ask = { [asked] in
            Task { @MainActor in
                do {
                    let value = try await asked(channel, sent["body"] ?? .null)
                    reply(200, Self.text(.object(["value": value])))
                } catch {
                    reply(500, Self.text(.object(["error": .string("\(error)")])))
                }
            }
            return ()
        }
        var after = 0
        if case let .number(count)? = sent["after"] { after = Int(count) }
        if orderOf(Self.string(sent["document"])), let heard = order?.heard, heard < after {
            order?.waiting.append((after, ask))
        } else {
            ask()
        }
    }

    // The source that tells `body` on `channel` to deckit's world.
    func tellSource(_ body: JSONValue, on channel: String) -> String {
        let message = String(decoding: Self.text(.object(["channel": .string(channel), "body": body])), as: UTF8.self)
        let symbol = String(decoding: Self.text(.string(Self.toldSymbol)), as: UTF8.self)
        return "globalThis[Symbol.for(\(symbol))]?.(\(message)); return null;"
    }

    // MARK: - Private
    // Whether what `document` sends is counted: a post or POST of a document after the current one begins the count
    // again, and one of a document before it is not counted.
    private func orderOf(_ document: String) -> Bool {
        if order?.document == document { return true }
        if let order, order.retired.contains(document) { return false }
        order = Order(document: document, retired: order.map { $0.retired.union([$0.document]) } ?? [])
        return true
    }

    private func release() {
        guard let heard = order?.heard else { return }
        let ready = order?.waiting.filter { $0.after <= heard } ?? []
        order?.waiting.removeAll { $0.after <= heard }
        for (_, ask) in ready { ask() }
    }

    private static func string(_ value: JSONValue?) -> String {
        if case let .string(text)? = value { return text }
        return ""
    }

    private static func text(_ value: JSONValue) -> Data {
        (try? JSONEncoder().encode(value)) ?? Data("null".utf8)
    }
}
