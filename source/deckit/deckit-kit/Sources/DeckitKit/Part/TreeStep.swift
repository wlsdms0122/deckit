//
//  TreeStep.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

// Where a key leaves a tree: the item picked and the groups unfolded.
struct TreeStep: Equatable {
    // MARK: - Property
    let selection: String?
    let expanded: Set<String>
}
