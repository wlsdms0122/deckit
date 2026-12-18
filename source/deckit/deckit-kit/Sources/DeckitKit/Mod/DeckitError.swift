//
//  DeckitError.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What a request of a handle is refused with, as a page's is: the stage it is refused at, its kind and its message,
// which is also what it says where it is described.
public struct DeckitError: LocalizedError, Equatable, Sendable, CustomStringConvertible {
    // MARK: - Property
    public let stage: String?
    public let kind: String?
    public let message: String

    public var description: String { message }
    public var errorDescription: String? { message }

    // MARK: - Initializer
    public init(stage: String? = nil, kind: String? = nil, _ message: String) {
        self.stage = stage
        self.kind = kind
        self.message = message
    }

    // A refusal of a call of `kind`.
    static func call(_ kind: String, _ message: String) -> DeckitError {
        DeckitError(stage: "call", kind: kind, message)
    }

    // MARK: - Public
    // MARK: - Private
}
