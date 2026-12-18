//
//  WebNotification.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck
import DeckitWire

// A notification a page showed, as `web-notified` tells it, pressed by `WebPage.click`.
public struct WebNotification: Equatable, Sendable {
    // MARK: - Property
    public let id: Int
    public let title: String
    public let body: String
    public let isSilent: Bool

    // MARK: - Initializer
    public init(id: Int, title: String, body: String, isSilent: Bool) {
        self.id = id
        self.title = title
        self.body = body
        self.isSilent = isSilent
    }

    // `{ notification, title, body, silent }`; nil without the notification's number.
    init?(_ members: [JSONName: JSONValue]) {
        guard case let .number(id)? = members["notification"] else { return nil }
        let title: String = if case let .string(title)? = members["title"] { title } else { "" }
        let body: String = if case let .string(body)? = members["body"] { body } else { "" }
        self.init(id: Int(id), title: title, body: body, isSilent: members["silent"] == .bool(true))
    }

    // MARK: - Public
    // MARK: - Private
}
