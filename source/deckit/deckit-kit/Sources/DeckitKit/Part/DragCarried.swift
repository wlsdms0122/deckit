//
//  DragCarried.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Deck

// What a drag source carries, as the page's `describe(item)` says it: a drop target of `kind` takes `payload`, and
// the label under the pointer shows `text` after the symbol named `icon`.
public struct DragCarried {
    // MARK: - Property
    public let kind: String
    public let payload: JSONValue
    public let text: String
    public let icon: String?

    // MARK: - Initializer
    public init(kind: String, payload: JSONValue, text: String, icon: String? = nil) {
        self.kind = kind
        self.payload = payload
        self.text = text
        self.icon = icon
    }
}
