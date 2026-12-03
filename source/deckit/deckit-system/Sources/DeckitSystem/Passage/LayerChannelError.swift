//
//  LayerChannelError.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

public enum LayerChannelError: Error, Equatable, CustomStringConvertible {
    // A layer bound a channel deckit binds as its own.
    case deckits(String)

    public var description: String {
        switch self {
        case let .deckits(name):
            "\(name) is deckit's, not a layer's to bind"
        }
    }
}
