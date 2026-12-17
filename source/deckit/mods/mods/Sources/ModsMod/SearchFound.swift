//
//  SearchFound.swift
//  ModsMod
//
//  Created by JSilver on 12/17/26.
//

// How well a query found a text: its tier first (`ModsSearch.exact` down to `ModsSearch.inside`), then its score.
struct SearchFound: Equatable {
    // MARK: - Property
    let tier: Int
    let score: Double
}
