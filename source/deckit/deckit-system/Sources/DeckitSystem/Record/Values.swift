//
//  Values.swift
//  DeckitSystem
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// The values of a mod that runs no page, kept in `storage` where the mod's pages keep theirs, as JSON text by key:
// erased with what its pages stored.
@MainActor
public final class Values {
    // MARK: - Property
    // MARK: - Initializer
    public init(storage: any PageStorage, passage: Passage, identity: Identity) {
        passage.declare([Channels.DeckitRecord.values])
        passage.answer(Channels.DeckitRecord.values) { payload, page in
            let mod = try identity.mod(from: page).id
            let key = payload["key"]?.text ?? ""
            switch payload["member"]?.text {
            case "get":
                let text = try await storage.value(of: mod, key: key)
                return text.flatMap { text in try? JSONValue(data: Data(text.utf8)) } ?? .null

            case "set":
                let value = payload["value"] ?? .null
                guard value != .null else {
                    throw CallError("storage.values.set: value is none", kind: "INVALID_ARGUMENT", stage: "call")
                }
                let text = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
                try await storage.setValue(of: mod, key: key, text: text)
                return .null

            case "remove":
                try await storage.setValue(of: mod, key: key, text: nil)
                return .null

            default:
                let member = payload["member"]?.text ?? ""
                throw CallError("storage.values has no member \(member)", kind: "INVALID_ARGUMENT", stage: "call")
            }
        }
    }

    // MARK: - Public
    // MARK: - Private
}
