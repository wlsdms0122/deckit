//
//  WindowAnchor.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// What a panel window stands under: the anchor `id` that the mod `mod` names in a window of its own.
public struct WindowAnchor: Equatable, Sendable {
    // MARK: - Property
    public let mod: String
    public let id: String

    // MARK: - Initializer
    public init(mod: String, id: String) {
        self.mod = mod
        self.id = id
    }
}
