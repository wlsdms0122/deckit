//
//  Setup.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// What each page deckit makes is, answered to the page as it starts, at once, so a page is built in one pass: the
// name a page that runs no mod was made by, or for a mod's page the layers stacked over deckit on it.
@MainActor
public final class Setup {
    // MARK: - Property
    private var layers: [Layer] = []

    // MARK: - Initializer
    public init(passage: Passage, identity: Identity) {
        passage.declare([Channels.DeckitSetup.setup])
        passage.answer(Channels.DeckitSetup.setup) { [weak self, identity] _, page in
            guard let self else { return .null }
            if let name = identity.name(of: page) { return .object(["page": .string(name)]) }
            let mod = try identity.mod(from: page)

            return .object(["layers": .array(layers.map { layer in
                .object(["name": .string(layer.name), "setup": layer.setup?(mod.id) ?? .null])
            })])
        }
    }

    // MARK: - Public
    // A layer stacks over deckit on each mod's page that starts from now on, once for a name.
    public func stack(_ layer: Layer) {
        guard !layers.contains(where: { stacked in stacked.name == layer.name }) else { return }
        layers.append(layer)
    }

    // The layers stacked, in the order they were stacked.
    public func stacked() -> [Layer] {
        layers
    }

    // MARK: - Private
}
