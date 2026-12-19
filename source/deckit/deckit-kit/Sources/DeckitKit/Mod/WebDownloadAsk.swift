//
//  WebDownloadAsk.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// A download a page started, as `web-saving` tells it, saved or not by the page's `shouldDownload`.
public struct WebDownloadAsk: Equatable, Sendable {
    // MARK: - Property
    public let id: Int
    public let url: String
    public let name: String
    public let mimeType: String
    public let expected: Int

    // MARK: - Initializer
    public init(id: Int, url: String, name: String, mimeType: String, expected: Int) {
        self.id = id
        self.url = url
        self.name = name
        self.mimeType = mimeType
        self.expected = expected
    }

    // `{ ask, url, name, mimeType, expected }`; nil without the ask's number.
    init?(_ members: [JSONName: JSONValue]) {
        guard case let .number(id)? = members["ask"] else { return nil }
        let text = { (name: JSONName) -> String in
            if case let .string(value)? = members[name] { return value }
            return ""
        }
        let expected: Int = if case let .number(expected)? = members["expected"] { Int(expected) } else { -1 }
        self.init(id: Int(id), url: text("url"), name: text("name"), mimeType: text("mimeType"), expected: expected)
    }

    // MARK: - Public
    // MARK: - Private
}
