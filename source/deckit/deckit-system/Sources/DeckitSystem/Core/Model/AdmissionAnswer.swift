//
//  AdmissionAnswer.swift
//  DeckitSystem
//
//  Created by JSilver on 11/15/26.
//

import Foundation
import Deck
import Deckit

// An admission as deckit answers it: `{ effects, seat }` for a user that sits, or `{ asking: { user } }` for one
// that waits for an answer.
public struct AdmissionAnswer: Sendable {
    // MARK: - Property
    public let effects: [EffectAnswer]?
    public let seat: Seat?
    public let asking: User?

    // MARK: - Initializer
    public init(_ admission: Admission, of deckit: Deckit) {
        switch admission {
        case let .seated(seat, effects):
            self.effects = effects.map { effect in EffectAnswer(effect, of: deckit) }
            self.seat = seat
            asking = nil

        case let .asking(user):
            effects = nil
            seat = nil
            asking = user
        }
    }

    // MARK: - Public
    // MARK: - Private
}
