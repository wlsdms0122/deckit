//
//  WindowAnchorRect.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// An anchor a window's mod names in the window's content: `id` among the mod's anchors, `rect` in the content, and
// `mod` the id of the one mod that may stand a view under it.
public struct WindowAnchorRect: Equatable, Sendable {
    // MARK: - Property
    public let id: String
    public let rect: CGRect
    public let mod: String

    // MARK: - Initializer
    public init(id: String, rect: CGRect, mod: String) {
        self.id = id
        self.rect = rect
        self.mod = mod
    }
}
