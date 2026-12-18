//
//  WebSiteAsk.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// A site's question on `web-asking`: the permissions an origin asks for, answered once by `WebPage.permit`.
public struct WebSiteAsk: Equatable, Sendable {
    // MARK: - Property
    public let id: Int
    public let origin: String
    public let permissions: [String]

    // MARK: - Initializer
    public init(id: Int, origin: String, permissions: [String]) {
        self.id = id
        self.origin = origin
        self.permissions = permissions
    }

    // `{ ask, origin, permissions }`; nil without the ask's id.
    init?(_ members: [JSONName: JSONValue]) {
        guard case let .number(id)? = members["ask"] else { return nil }
        let origin: String = if case let .string(origin)? = members["origin"] { origin } else { "" }
        let permissions: [String] = if case let .array(names)? = members["permissions"] {
            names.compactMap { name in if case let .string(name) = name { name } else { nil } }
        } else {
            []
        }
        self.init(id: Int(id), origin: origin, permissions: permissions)
    }

    // MARK: - Public
    // MARK: - Private
}
