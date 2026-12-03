//
//  Records.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// A mod's records are the core's to keep: JSON by key, kept as the text it is handed. A mod reaches its own records
// and no one else's: which ones is who asked.
@MainActor
public final class Records {
    // MARK: - Property
    // The channels it declares as deckit's own.
    private static let channels = [
        Channels.DeckitRecord.readRecord,
        Channels.DeckitRecord.writeRecord,
        Channels.DeckitRecord.removeRecord,
        Channels.DeckitRecord.recordKeys
    ]

    // MARK: - Initializer
    public init(core: Core, passage: Passage, identity: Identity) {
        passage.declare(Self.channels)
        passage.answer(Channels.DeckitRecord.readRecord) { payload, page in
            let mod = try identity.mod(from: page).id
            let text = try await core.readRecord(mod: mod, key: payload["key"]?.text ?? "")

            return Self.value(of: text)
        }
        passage.answer(Channels.DeckitRecord.writeRecord) { payload, page in
            let mod = try identity.mod(from: page).id
            let text = String(decoding: try JSONEncoder().encode(payload["value"] ?? .null), as: UTF8.self)
            try await core.writeRecord(mod: mod, key: payload["key"]?.text ?? "", text: text)

            return .bool(true)
        }
        passage.answer(Channels.DeckitRecord.removeRecord) { payload, page in
            let mod = try identity.mod(from: page).id
            try await core.removeRecord(mod: mod, key: payload["key"]?.text ?? "")

            return .bool(true)
        }
        passage.answer(Channels.DeckitRecord.recordKeys) { _, page in
            let mod = try identity.mod(from: page).id

            return .array(try await core.recordKeys(mod: mod).map(JSONValue.string))
        }
    }

    // MARK: - Public
    // MARK: - Private
    // A record whose file is not JSON, one edited by hand, holds no value.
    private static func value(of text: String?) -> JSONValue {
        guard let text, let value = try? JSONValue(data: Data(text.utf8)) else { return .null }
        return value
    }
}
