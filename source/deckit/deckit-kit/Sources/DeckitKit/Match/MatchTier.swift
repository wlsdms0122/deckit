//
//  MatchTier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// How a query was found in a text, the tier deciding before the score so the order stays predictable: the whole
// text, its start, at a word's start or the words' initials, elsewhere in it, or its letters in order, apart.
public enum MatchTier: Int, Comparable, Sendable {
    case spread = 1
    case inside
    case word
    case prefix
    case exact

    // MARK: - Public
    public static func < (lhs: MatchTier, rhs: MatchTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
