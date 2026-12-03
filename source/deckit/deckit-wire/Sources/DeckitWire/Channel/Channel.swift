//
//  Channel.swift
//  DeckitWire
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// A channel between main and a page, as its protocol.js declares it (deckit-sdk/deckit/channel: pageToMain,
// mainToPage): its name, where it goes, what a page may send on it, whether it is answered and at once, and who may
// send it. One that goes to a page carries no fields and no guard.
public struct Channel: Hashable, Sendable {
    public enum Direction: String, Hashable, Sendable {
        case main
        case page
    }

    // MARK: - Property
    public let name: String
    public let to: Direction
    public let fields: [Field]
    public let reply: Bool
    public let sync: Bool
    public let `guard`: Guard?

    // MARK: - Initializer
    public init(name: String, to: Direction, fields: [Field], reply: Bool, sync: Bool, guard: Guard?) {
        self.name = name
        self.to = to
        self.fields = fields
        self.reply = reply
        self.sync = sync
        self.guard = `guard`
    }

    // MARK: - Public
    // MARK: - Private
}
