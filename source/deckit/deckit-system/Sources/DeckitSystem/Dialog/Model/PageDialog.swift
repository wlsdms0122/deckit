//
//  PageDialog.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// A dialog a page asks: `kind` `alert`, `confirm`, `prompt` or `leave`, `value` the prompt's starting text and `origin`
// the asking frame's.
public struct PageDialog: Equatable, Sendable {
    // MARK: - Property
    public let kind: String
    public let message: String
    public let value: String
    public let origin: String

    // MARK: - Initializer
    public init(kind: String, message: String, value: String = "", origin: String) {
        self.kind = kind
        self.message = message
        self.value = value
        self.origin = origin
    }
}
