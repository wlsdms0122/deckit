//
//  About.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// Which deckit this is, its version and the hash of its sources, the name it runs under, and the person's home folder.
public struct About: Sendable {
    // MARK: - Property
    public let version: String
    public let source: String
    public let name: String
    public let home: URL

    // MARK: - Initializer
    public init(version: String, source: String, name: String, home: URL) {
        self.version = version
        self.source = source
        self.name = name
        self.home = home
    }

    // MARK: - Public
    // MARK: - Private
}
