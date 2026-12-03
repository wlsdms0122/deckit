//
//  DialogAnswers.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// What answers the dialogs up: the first answer is the page's, `value` what it is replied (a boolean for `confirm` and
// `leave`, the text or null for `prompt`), and a later one, or one for no dialog up, does nothing.
@MainActor
public struct DialogAnswers {
    // MARK: - Property
    let answered: @MainActor (Int, JSONValue) -> Void
    let refused: @MainActor (Int) -> Void

    // MARK: - Public
    public func answer(_ ask: Int, _ value: JSONValue) {
        answered(ask, value)
    }

    public func refuse(_ ask: Int) {
        refused(ask)
    }
}
