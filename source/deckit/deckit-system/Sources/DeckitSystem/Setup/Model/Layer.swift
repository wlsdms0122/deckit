//
//  Layer.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// A layer stacked over deckit on each mod's page, by its name: `setup(id)`, where given, answers what the layer is
// handed on the page of the mod `id` as it starts, `keeps`, where given, is what it keeps of a mod outside deckit, and
// `state`, where given, what it keeps between runs, read as deckit starts.
public struct Layer {
    // What a layer keeps of a mod outside deckit: `kept(id)`, whether it keeps anything of the mod `id`, and
    // `erase(id)`, that erased.
    public struct Keeps {
        public let kept: @MainActor (String) async -> Bool
        public let erase: @MainActor (String) async throws -> Void

        public init(
            kept: @escaping @MainActor (String) async -> Bool,
            erase: @escaping @MainActor (String) async throws -> Void
        ) {
            self.kept = kept
            self.erase = erase
        }
    }

    // MARK: - Property
    public let name: String
    public let setup: ((String) -> JSONValue)?
    public let keeps: Keeps?
    public let state: KeptState?

    // MARK: - Initializer
    public init(
        name: String,
        setup: ((String) -> JSONValue)? = nil,
        keeps: Keeps? = nil,
        state: KeptState? = nil
    ) {
        self.name = name
        self.setup = setup
        self.keeps = keeps
        self.state = state
    }

    // MARK: - Public
    // MARK: - Private
}
