//
//  Engine.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// What runs the app: `key` its name in lower case, `name` as a person reads it.
public struct Engine: Equatable, Sendable {
    // MARK: - Property
    public let key: String
    public let name: String
    public let version: String

    // MARK: - Initializer
    public init(key: String, name: String, version: String) {
        self.key = key
        self.name = name
        self.version = version
    }

    // MARK: - Public
    // MARK: - Private
}
