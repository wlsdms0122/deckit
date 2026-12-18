//
//  PlaygroundPart.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

// A part of the kit the playground shows: its `id`, its `name`, a `line` of what it is, the `kitType` that makes
// it, the `group` it is listed in and the `keywords` a search finds it by besides those.
struct PlaygroundPart: Equatable, Identifiable, Sendable {
    // MARK: - Property
    let id: String
    let name: String
    let line: String
    let kitType: String
    let group: PlaygroundGroup
    let keywords: [String]

    // MARK: - Initializer
    init(
        _ id: String,
        name: String,
        line: String,
        kitType: String,
        group: PlaygroundGroup,
        keywords: [String] = []
    ) {
        self.id = id
        self.name = name
        self.line = line
        self.kitType = kitType
        self.group = group
        self.keywords = keywords
    }

    // MARK: - Public
    // Whether every word of `query` is in its name, id, line, kit type or a keyword, by any case.
    func matches(_ query: String) -> Bool {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        let text = ([id, name, line, kitType] + keywords).joined(separator: " ").lowercased()
        return words.allSatisfy { text.contains($0) }
    }
}
