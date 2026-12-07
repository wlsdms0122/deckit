//
//  Field.swift
//  DeckitWire
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// What a page may send under one key of a channel, of one kind, and whether it may be absent. The key `...` (`rest`)
// lets every key the other fields do not name pass.
public struct Field: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        case string
        case number
        // A number with no fraction that a number holds exactly.
        case integer
        case boolean
        case object
        case array
        case any
    }

    // MARK: - Property
    public static let rest = "..."

    public let name: String
    public let kind: Kind
    public let optional: Bool

    // MARK: - Initializer
    public init(_ name: String, _ kind: Kind, optional: Bool = false) {
        self.name = name
        self.kind = kind
        self.optional = optional
    }

    // MARK: - Public
    // MARK: - Private
}
