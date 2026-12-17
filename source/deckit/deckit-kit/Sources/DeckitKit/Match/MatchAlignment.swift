//
//  MatchAlignment.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// The best placing of a word's letters in a text the scoring table finds, with its score.
struct MatchAlignment {
    // MARK: - Property
    let score: Double
    let positions: [Int]
}
