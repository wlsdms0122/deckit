//
//  WebOpening.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// A window a page opened, as `web-opening` tells it: the page the shell made for it, if it made one, the address it
// opens, and whether opening it elsewhere brings that app forward.
public struct WebOpening: Equatable, Sendable {
    // MARK: - Property
    public let page: Int?
    public let url: String
    public let activates: Bool

    // No address, or `about:blank`.
    public var isBlank: Bool {
        url.isEmpty || url.range(of: "^about:blank(?:[?#]|$)", options: [.regularExpression, .caseInsensitive]) != nil
    }

    // MARK: - Initializer
    public init(page: Int?, url: String, activates: Bool) {
        self.page = page
        self.url = url
        self.activates = activates
    }

    // `{ page, url, activates }`; nil without the address.
    init?(_ members: [JSONName: JSONValue]) {
        guard case let .string(url)? = members["url"] else { return nil }
        let page: Int? = if case let .number(page)? = members["page"] { Int(page) } else { nil }
        self.init(page: page, url: url, activates: members["activates"] != .bool(false))
    }

    // MARK: - Public
    // MARK: - Private
}
