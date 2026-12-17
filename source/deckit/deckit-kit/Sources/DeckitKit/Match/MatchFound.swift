//
//  MatchFound.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// How well a query found an entry: its tier, `raw` the tier before the fields' caps, its score, and where in the
// name the query's letters are.
public struct MatchFound: Equatable, Sendable {
    // MARK: - Property
    public let tier: MatchTier
    public let raw: MatchTier
    public let score: Double
    public let at: [Int]

    // MARK: - Public
    // Whether this ranks before `other`: the tier first, then the score.
    public func beats(_ other: MatchFound) -> Bool {
        tier != other.tier ? tier > other.tier : score > other.score
    }
}
