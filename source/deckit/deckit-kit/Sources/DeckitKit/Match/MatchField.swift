//
//  MatchField.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// A text an entry is found by. The first field of an entry is its name. `cap` is the best tier a word found here
// counts as, `weight` scales its score, and a field that `isName` is also tried with the whole query as one phrase.
public struct MatchField: Sendable {
    // MARK: - Property
    public let text: String
    public let isName: Bool
    public let weight: Double
    public let cap: MatchTier

    // MARK: - Initializer
    public init(_ text: String, isName: Bool = false, weight: Double = 1, cap: MatchTier = .exact) {
        self.text = text
        self.isName = isName
        self.weight = weight
        self.cap = cap
    }
}
