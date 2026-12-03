//
//  Contributions.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// What mods declare to an interface under `contributes` in their manifests, as the core hands it to the interface's
// owner: each entry with its mod and that mod's credential.
@MainActor
public final class Contributions {
    // MARK: - Property
    // MARK: - Initializer
    public init(core: Core, passage: Passage, identity: Identity) {
        passage.declare([Channels.DeckitContribution.contributions])
        passage.answer(Channels.DeckitContribution.contributions) { payload, page in
            let mod = try identity.mod(from: page).id
            let declarations = try await core.contributions(to: payload["interface"]?.text ?? "", for: mod)

            return .array(try declarations.map(JSONValue.init(encoding:)))
        }
    }

    // MARK: - Public
    // MARK: - Private
}
