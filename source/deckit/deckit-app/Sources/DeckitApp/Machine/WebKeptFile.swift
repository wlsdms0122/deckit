//
//  WebKeptFile.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import Deck
import DeckitWeb

// What the web engine keeps, kept in `web.json` of the data folder.
@MainActor
final class WebKeptFile: WebKeeping {
    // MARK: - Property
    private let file: URL
    private var kept: [String: JSONValue]

    // MARK: - Initializer
    init(data: URL) {
        file = data.appending(path: "web.json")
        kept = (try? JSONDecoder().decode([String: JSONValue].self, from: Data(contentsOf: file))) ?? [:]
    }

    // MARK: - Public
    func read(_ key: String) -> JSONValue? {
        kept[key]
    }

    func write(_ key: String, _ value: JSONValue) {
        kept[key] = value
        if let data = try? JSONEncoder().encode(kept) { try? data.write(to: file, options: .atomic) }
    }

    // MARK: - Private
}
