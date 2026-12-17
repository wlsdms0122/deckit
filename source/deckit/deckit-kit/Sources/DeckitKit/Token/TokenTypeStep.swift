//
//  TokenTypeStep.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A step of the token's type scale: its size and line height in points, and its weight as CSS has it (400, 600).
public struct TokenTypeStep: Equatable, Sendable {
    // MARK: - Property
    public let size: Double
    public let weight: Double
    public let lineHeight: Double

    public var font: Font {
        .system(size: size, weight: weight >= 600 ? .semibold : weight >= 500 ? .medium : .regular)
    }

    // The room between lines a SwiftUI text needs to stand at the line height.
    public var lineSpacing: Double {
        max(0, lineHeight - size * 1.2)
    }

    // MARK: - Initializer
    public init(size: Double, weight: Double, lineHeight: Double) {
        self.size = size
        self.weight = weight
        self.lineHeight = lineHeight
    }
}
