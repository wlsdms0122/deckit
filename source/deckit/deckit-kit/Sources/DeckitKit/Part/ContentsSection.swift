//
//  ContentsSection.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// A section of a table of contents: its `id`, the `title` its item and its view are named by, and the kit icon
// `glyph` its item shows.
public struct ContentsSection: Identifiable, Hashable, Sendable {
    // MARK: - Property
    public let id: String
    public let title: String
    public let glyph: String

    // MARK: - Initializer
    public init(id: String, title: String, glyph: String) {
        self.id = id
        self.title = title
        self.glyph = glyph
    }
}
