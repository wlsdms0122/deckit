//
//  PageMod.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// The mod a page runs: its id and the ids of the permissions its run is granted.
public struct PageMod: Equatable, Sendable {
    // MARK: - Property
    public let id: String
    public let granted: [String]

    // MARK: - Initializer
    public init(id: String, granted: [String]) {
        self.id = id
        self.granted = granted
    }

    // MARK: - Public
    // MARK: - Private
}
