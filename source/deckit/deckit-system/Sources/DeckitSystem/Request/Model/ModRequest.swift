//
//  ModRequest.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// A request one mod makes of another: `from` the id of the mod that asks, `to` that of the mod asked.
public struct ModRequest: Equatable, Sendable {
    // MARK: - Property
    public let from: String
    public let to: String

    // MARK: - Initializer
    public init(from: String, to: String) {
        self.from = from
        self.to = to
    }

    // MARK: - Public
    // MARK: - Private
}
