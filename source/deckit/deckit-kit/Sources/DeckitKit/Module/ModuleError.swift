//
//  ModuleError.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// An error that crosses to the page as it is: its message, and `kind`, which the page reads as `error.kind`.
public struct ModuleError: Error, Equatable, Sendable, CustomStringConvertible {
    // MARK: - Property
    public let kind: String?
    public let message: String

    public var description: String { message }

    // MARK: - Initializer
    public init(kind: String? = nil, _ message: String) {
        self.kind = kind
        self.message = message
    }

    // MARK: - Public
    // MARK: - Private
}
