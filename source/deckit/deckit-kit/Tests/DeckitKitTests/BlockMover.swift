//
//  BlockMover.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import Observation

// Where a moving block stands, from the left, and whether it is moving.
@MainActor
@Observable
final class BlockMover {
    // MARK: - Property
    var place = 0.0
    var moving = false
}
