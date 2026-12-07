//
//  KeptState.swift
//  DeckitSystem
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// What a layer keeps between runs, as the person left it: JSON by key in the folder of the state named `folder`, read
// from the core once (`load`) before anything reads it. A read answers from what was read, at once. A write answers
// once the core has kept it, and one refused is taken back, unless the key was written again since. State not read
// reads as none and is refused a write.
@MainActor
public final class KeptState {
    // MARK: - Property
    public let folder: String
    public var isRead: Bool { core != nil }
    private var core: Core?
    private var log: Log?
    private var texts: [String: String] = [:]

    // MARK: - Initializer
    public init(folder: String) {
        self.folder = folder
    }

    // MARK: - Public
    // What the core keeps in the folder, read; a write refused is logged to `log`.
    public func load(from core: Core, log: Log) async throws {
        let entries = try await core.allState().filter { entry in entry.folder == folder }
        texts = Dictionary(entries.map { entry in (entry.key, entry.text) }) { _, last in last }
        self.core = core
        self.log = log
    }

    // The value kept by `key`, or nil for none, as for a file that holds no JSON.
    public func read(_ key: String) -> JSONValue? {
        texts[key].flatMap { text in try? JSONValue(data: Data(text.utf8)) }
    }

    public func write(_ key: String, _ value: JSONValue) async throws {
        guard let core else { throw CallError("the state \(folder) was not read") }
        let before = texts[key]
        let text = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
        texts[key] = text
        do {
            try await core.writeState(folder: folder, key: key, text: text)
        } catch {
            log?.error("state \(folder)/\(key) was not kept: \(error)")
            if texts[key] == text { texts[key] = before }
            throw error
        }
    }
}
