//
//  WindowOptions.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// A window to open: `name` one per run, opening the one open orders it front; `level` 'normal', 'overlay' or 'panel';
// its size in points where given, its title, and what it shows.
public struct WindowOptions {
    // MARK: - Property
    public let name: String
    public let level: String
    public let width: Double?
    public let height: Double?
    public let title: String?
    public let content: WindowContent

    // MARK: - Initializer
    public init(
        name: String,
        level: String = "normal",
        width: Double? = nil,
        height: Double? = nil,
        title: String? = nil,
        content: WindowContent
    ) {
        self.name = name
        self.level = level
        self.width = width
        self.height = height
        self.title = title
        self.content = content
    }
}
