//
//  Envelope.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import DeckitWire

// What carries every channel's message between main and a page, held to these before the message inside is read: a
// page tells and asks `{ channel, payload }`, and answers main's question `{ channel, id, value|error }`.
enum Envelope {
    static let told = Channel(
        name: "a page's tell",
        to: .main,
        fields: [Field("channel", .string), Field("payload", .object)],
        reply: false,
        sync: false,
        guard: nil
    )
    static let asked = Channel(
        name: "a page's question",
        to: .main,
        fields: [Field("channel", .string), Field("payload", .object)],
        reply: true,
        sync: false,
        guard: nil
    )
    static let askedSync = Channel(
        name: "a page's sync question",
        to: .main,
        fields: [Field("channel", .string), Field("payload", .object)],
        reply: true,
        sync: true,
        guard: nil
    )
    static let answer = Channel(
        name: "a page's answer",
        to: .main,
        fields: [
            Field("channel", .string),
            Field("id", .number),
            Field("value", .any, optional: true),
            Field("error", .object, optional: true)
        ],
        reply: false,
        sync: false,
        guard: nil
    )
}
