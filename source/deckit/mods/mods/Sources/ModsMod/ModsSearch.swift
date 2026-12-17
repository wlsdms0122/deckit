//
//  ModsSearch.swift
//  ModsMod
//
//  Created by JSilver on 12/17/26.
//

import DeckitKit

// The mods a query finds by their names and keywords, best first, as the web mod's search finds them
// (src/search/search.js): each word typed is found in the name, or in the keywords at a weight of 0.8 and no tier
// above inside. Every mod, as given, for nothing typed.
enum ModsSearch {
    static func search(_ mods: [ShellApp], _ query: String) -> [ShellApp] {
        guard !query.allSatisfy(\.isWhitespace) else { return mods }
        let found = mods.compactMap { mod in
            Match.find(
                in: [
                    MatchField(mod.name, isName: true),
                    MatchField(mod.keywords.joined(separator: " "), weight: 0.8, cap: .inside)
                ],
                query
            ).map { found in ModsFound(mod: mod, found: found) }
        }

        return found
            .enumerated()
            .sorted { left, right in
                let one = left.element.found
                let other = right.element.found
                guard one.tier == other.tier, one.score == other.score else { return one.beats(other) }
                return left.offset < right.offset
            }
            .map(\.element.mod)
    }
}
