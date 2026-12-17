//
//  ShellApp.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// An app mod as the shell lists it: its id, the name and icon it shows, the words it is found by, whether it has a
// normal window open, and whether it asks for the local seat's attention.
public struct ShellApp: Equatable, Sendable {
    // MARK: - Property
    public let id: String
    public let name: String
    public let icon: String
    public let keywords: [String]
    public let open: Bool
    public let attention: Bool

    // MARK: - Initializer
    public init(id: String, name: String, icon: String, keywords: [String], open: Bool, attention: Bool) {
        self.id = id
        self.name = name
        self.icon = icon
        self.keywords = keywords
        self.open = open
        self.attention = attention
    }
}
