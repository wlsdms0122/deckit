//
//  WebFound.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// What a find in a page came to, as the shell tells it on `web-found`: how many matches and which is active.
public struct WebFound: Equatable, Sendable {
    // MARK: - Property
    public let matches: Int
    public let active: Int

    // MARK: - Initializer
    public init(matches: Int, active: Int) {
        self.matches = matches
        self.active = active
    }

    // `{ matches, active }`; nil without either.
    init?(_ members: [JSONName: JSONValue]) {
        guard case let .number(matches)? = members["matches"], case let .number(active)? = members["active"] else {
            return nil
        }
        self.init(matches: Int(matches), active: Int(active))
    }

    // MARK: - Public
    // MARK: - Private
}
