//
//  Layer.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// A layer stacked over deckit on each mod's page, by its name: `setup(id)`, where given, answers what the layer is
// handed on the page of the mod `id` as it starts.
public struct Layer {
    // MARK: - Property
    public let name: String
    public let setup: ((String) -> JSONValue)?

    // MARK: - Initializer
    public init(name: String, setup: ((String) -> JSONValue)? = nil) {
        self.name = name
        self.setup = setup
    }

    // MARK: - Public
    // MARK: - Private
}
