//
//  CoreError.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

public enum CoreError: Refusal, Equatable {
    // A call came before `initialize`.
    case notInitialized
    // `initialize` came after deckit exists.
    case initializedTwice

    public var message: String {
        switch self {
        case .notInitialized:
            "the core is not initialized"

        case .initializedTwice:
            "the core is initialized once"
        }
    }
}
