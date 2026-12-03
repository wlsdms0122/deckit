//
//  EffectAnswer.swift
//  DeckitSystem
//
//  Created by JSilver on 11/6/26.
//

import Foundation
import Deck
import Deckit

// An effect as deckit answers it: deck's, with the mod a sandbox a page hosts opens for as the catalog reads it, what a
// run is refused with at launch, what a lifecycle that waits is told the mod it waits for is refused with, and what one
// that reaches is refused with.
public struct EffectAnswer: Sendable {
    // MARK: - Property
    public let effect: Effect
    public let found: Mod?
    public let refusal: (any Refusal)?

    // MARK: - Initializer
    public init(_ effect: Effect, of deckit: Deckit) {
        self.effect = effect
        switch effect {
        case let .open(job):
            switch job.host {
            case .page:
                found = deckit.catalog.loading.first { mod in mod.manifest.id == job.principal }

            case .transport:
                found = nil
            }
            refusal = nil

        case let .tell(_, run), let .keep(run):
            found = nil
            refusal = deckit.refusal(of: run)

        case let .wait(_, _, service):
            found = nil
            refusal = deckit.refusal(reaching: service)

        case let .refuse(_, _, refused):
            found = nil
            refusal = refused

        default:
            found = nil
            refusal = nil
        }
    }

    // MARK: - Public
    // MARK: - Private
}
