//
//  DropPlace.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// The place a drop target answers under the pointer: `mark` is the mark that lights while the thing is over it, and
// a place that `stays` is where the thing already is, outlined and never dropped on.
public struct DropPlace: Equatable {
    // MARK: - Property
    public let mark: String
    public let stays: Bool

    // MARK: - Initializer
    public init(mark: String, stays: Bool = false) {
        self.mark = mark
        self.stays = stays
    }
}
