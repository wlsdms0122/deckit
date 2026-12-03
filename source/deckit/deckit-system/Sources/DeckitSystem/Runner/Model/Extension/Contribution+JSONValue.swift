//
//  Contribution+JSONValue.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

extension Contribution {
    // MARK: - Property
    // MARK: - Initializer
    // What a page reports a run contributes, `{ exportedIn, awaits }` beside what the layers added: those two alone.
    init(_ value: JSONValue?) {
        self.init(
            exportedIn: Self.counts(value?.members?["exportedIn"]),
            awaits: Self.counts(value?.members?["awaits"])
        )
    }

    // MARK: - Public
    // MARK: - Private
    private static func counts(_ value: JSONValue?) -> [String: Int] {
        var counts: [String: Int] = [:]
        for (name, count) in value?.members ?? [:] {
            if let number = count.number { counts[name.text] = Int(number) }
        }

        return counts
    }
}
