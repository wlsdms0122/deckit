//
//  WebLoadFailure.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// A load that failed before anything of it committed, as the shell tells it: the address that failed and its kind.
public struct WebLoadFailure: Equatable, Sendable {
    // MARK: - Property
    public let url: String
    public let kind: String

    // MARK: - Initializer
    public init(url: String, kind: String) {
        self.url = url
        self.kind = kind
    }

    // `{ url, kind }`; nil for anything else.
    init?(_ told: JSONValue?) {
        guard case let .object(members)? = told, case let .string(url)? = members["url"],
            case let .string(kind)? = members["kind"]
        else { return nil }
        self.init(url: url, kind: kind)
    }

    // MARK: - Public
    // MARK: - Private
}
