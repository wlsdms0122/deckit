//
//  PageLog.swift
//  DeckitSystem
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// What a page says to deckit's log, written under the name main knows the page by: its mod's id, the name it was
// made by, or `page`. A level other than info, warn or error is info; each part is its text, or its JSON.
@MainActor
public final class PageLog {
    // MARK: - Property
    // MARK: - Initializer
    public init(passage: Passage, identity: Identity, log: Log) {
        passage.declare([Channels.DeckitLog.line])
        passage.hear(Channels.DeckitLog.line) { payload, page in
            let place = identity.mod(of: page)?.id ?? identity.name(of: page) ?? "page"
            let level = payload["level"]?.text.flatMap(Log.Level.init(rawValue:)) ?? .info
            let parts = (payload["parts"]?.items ?? []).map(Self.text(of:))
            log.write(parts.joined(separator: " "), level: level, from: place)
        }
    }

    // MARK: - Public
    // MARK: - Private
    private static func text(of part: JSONValue) -> String {
        if let text = part.text { return text }

        return (try? JSONEncoder().encode(part)).map { data in String(decoding: data, as: UTF8.self) } ?? ""
    }
}
