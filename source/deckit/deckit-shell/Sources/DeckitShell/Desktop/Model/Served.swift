//
//  Served.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import DeckitWire

// What the shell names to deckit as it serves the seats, as plain data: the kinds of device it takes, the outputs it
// reads and the outputs it tells.
public enum Served {
    // A kind of device: the `types` of its events and the `fields` beside `event` and `type`.
    public struct Device: Hashable, Sendable {
        public let types: [String]
        public let fields: [Field]
    }

    // An output told: the `fields` it tells beside `of`, and `on`, whether a seat is told it from the moment it opens.
    public struct Told: Hashable, Sendable {
        public let fields: [Field]
        public let on: Bool
    }

    // MARK: - Property
    // How a reading of the desktop, a window or a node is asked.
    public static let reading: [Field] = [
        Field("window", .string, optional: true),
        Field("ref", .string, optional: true),
        Field("depth", .integer, optional: true),
        Field("roles", .array, optional: true),
        Field("all", .boolean, optional: true),
        Field("items", .integer, optional: true),
        Field("text", .integer, optional: true),
        Field("lines", .integer, optional: true),
        Field("format", .string, optional: true)
    ]

    // The kinds of device. A pointer's place is the desktop point `x`, `y`, or `ref`, what a reading named. No device
    // has `source`, `carried` or `page`, which no party sends.
    public static let events: [String: Device] = [
        "pointer": Device(
            types: ["move", "down", "up", "scroll"],
            fields: [
                Field("x", .number, optional: true),
                Field("y", .number, optional: true),
                Field("ref", .string, optional: true),
                Field("button", .integer, optional: true),
                Field("buttons", .array, optional: true),
                Field("modifiers", .array, optional: true),
                Field("count", .integer, optional: true),
                Field("dx", .number, optional: true),
                Field("dy", .number, optional: true)
            ]
        ),
        "key": Device(
            types: ["down", "up"],
            fields: [
                Field("code", .string),
                Field("key", .string),
                Field("modifiers", .array, optional: true),
                Field("repeat", .boolean, optional: true)
            ]
        ),
        "text": Device(
            types: ["insert", "compose", "commit", "cancel"],
            fields: [Field("text", .string, optional: true)]
        ),
        // Plain text pasted from the seat's clipboard, which its party holds.
        "clipboard": Device(types: ["paste"], fields: [Field("text", .string, optional: true)])
    ]

    // The outputs read, each with the fields it is asked with beside `of`.
    public static let reads: [String: [Field]] = [
        "desktop": reading,
        "window": reading,
        "node": reading,
        // What changed since a mark.
        "changes": [Field("since", .integer, optional: true)],
        // A picture of the desktop, or of the window, the node or the rect named.
        "picture": [
            Field("window", .string, optional: true),
            Field("ref", .string, optional: true),
            Field("rect", .object, optional: true),
            Field("scale", .number, optional: true)
        ]
    ]

    // The outputs told.
    public static let tells: [String: Told] = [
        // The desktop changed: the mark it is at now.
        "changes": Told(fields: [Field("mark", .integer)], on: false),
        // The text a key of the seat's copied or cut, for the clipboard its party holds.
        "clipboard": Told(fields: [Field("text", .string)], on: true)
    ]
}
