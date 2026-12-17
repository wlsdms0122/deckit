//
//  ModsSearch.swift
//  ModsMod
//
//  Created by JSilver on 12/17/26.
//

import DeckitKit

// The mods a query finds by their names and keywords, best first, by the rule of the web mod's search: each word typed
// is found in the name, or in the keywords at a weight of 0.8 and no tier above inside; the tier decides before the
// score. Every mod, as given, for nothing typed.
enum ModsSearch {
    static let exact = 5
    static let prefix = 4
    static let word = 3
    static let inside = 2

    static func search(_ mods: [ShellApp], _ query: String) -> [ShellApp] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return mods }
        let found = mods.compactMap { mod in found(mod, words).map { (mod: mod, found: $0) } }
        return found
            .enumerated()
            .sorted { left, right in
                let one = left.element.found
                let other = right.element.found
                if one.tier != other.tier { return one.tier > other.tier }
                if one.score != other.score { return one.score > other.score }
                return left.offset < right.offset
            }
            .map(\.element.mod)
    }

    // How well `words` find `mod`: nil where a word is in neither its name nor its keywords.
    static func found(_ mod: ShellApp, _ words: [String]) -> SearchFound? {
        let name = mod.name.lowercased()
        let keywords = mod.keywords.joined(separator: " ").lowercased()
        var tier = exact
        var score = 0.0
        for word in words {
            let inName = match(name, word)
            let inKeywords = match(keywords, word).map {
                SearchFound(tier: min($0.tier, inside), score: $0.score * 0.8)
            }
            guard let best = [inName, inKeywords].compactMap({ $0 }).max(by: Self.isBelow) else { return nil }
            tier = min(tier, best.tier)
            score += best.score
        }
        return SearchFound(tier: tier, score: score)
    }

    // Where `word` stands in `text`: the whole text, its start, a word's start or inside it, scored by how much of
    // the text it covers.
    private static func match(_ text: String, _ word: String) -> SearchFound? {
        guard !text.isEmpty, let range = text.range(of: word) else { return nil }
        let score = Double(word.count) / Double(text.count)
        if text == word { return SearchFound(tier: exact, score: score) }
        if range.lowerBound == text.startIndex { return SearchFound(tier: prefix, score: score) }
        let wordStart = text.ranges(of: word).contains { found in
            !text[text.index(before: found.lowerBound)].isLetter
        }
        return SearchFound(tier: wordStart ? Self.word : inside, score: score)
    }

    private static func isBelow(_ one: SearchFound, _ other: SearchFound) -> Bool {
        one.tier != other.tier ? one.tier < other.tier : one.score < other.score
    }
}
