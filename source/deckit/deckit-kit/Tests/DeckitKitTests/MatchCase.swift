//
//  MatchCase.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import Testing
import DeckitKit

// A text, a query, and how the SDK's matching finds it.
struct MatchCase: Sendable, CustomTestStringConvertible {
    // MARK: - Property
    let text: String
    let query: String
    let tier: MatchTier
    let score: Double
    let at: [Int]
    var testDescription: String { "\(query) in \(text)" }

    // MARK: - Initializer
    init(_ text: String, _ query: String, _ tier: MatchTier, _ score: Double, _ at: [Int]) {
        self.text = text
        self.query = query
        self.tier = tier
        self.score = score
        self.at = at
    }
}
