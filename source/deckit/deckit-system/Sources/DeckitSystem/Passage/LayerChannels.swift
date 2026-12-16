//
//  LayerChannels.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// What a layer on deckit binds its own channels with: as the passage binds deckit's, and refused for a channel deckit
// binds as its own.
@MainActor
public struct LayerChannels {
    // MARK: - Property
    private let passage: Passage

    // MARK: - Initializer
    init(passage: Passage) {
        self.passage = passage
    }

    // MARK: - Public
    public func answer(_ channel: Channel, with answer: @escaping Passage.Answer) throws {
        try layers(channel)
        passage.bind(channel, answer)
    }

    public func hear(_ channel: Channel, with listener: @escaping Passage.Listener) throws {
        try layers(channel)
        passage.bind(channel, listener)
    }

    public func tell(_ page: any Page, on channel: Channel, _ payload: JSONValue = .object([:])) throws {
        try layers(channel)
        passage.send(page, on: channel, payload)
    }

    public func ask(
        _ page: any Page,
        on channel: Channel,
        _ payload: JSONValue = .object([:]),
        timeout: TimeInterval? = nil
    ) async throws -> JSONValue {
        try layers(channel)
        return try await passage.question(page, on: channel, payload, timeout: timeout)
    }

    // The principal a page runs, whichever kind of page it is, or nil for one that runs none.
    public func principal(of page: any Page) -> String? {
        passage.identity.mod(of: page)?.id
    }

    // What a layer set up for the page's current document lasts as long as it (Identity.whenEnds).
    @discardableResult
    public func whenEnds(_ page: any Page, undo: @escaping (PageEnding) -> Void) -> () -> Void {
        passage.identity.whenEnds(page, undo: undo)
    }

    // MARK: - Private
    private func layers(_ channel: Channel) throws {
        guard !passage.owns(channel) else { throw LayerChannelError.deckits(channel.name) }
    }
}
