//
//  MatchPlacing.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// Where a word's letters stand in a text, with the tier and score they find it at.
struct MatchPlacing {
    // MARK: - Property
    let tier: MatchTier
    let score: Double
    let positions: [Int]

    // MARK: - Public
    func beats(_ other: MatchPlacing?) -> Bool {
        guard let other else { return true }
        return tier > other.tier || (tier == other.tier && score > other.score)
    }
}
