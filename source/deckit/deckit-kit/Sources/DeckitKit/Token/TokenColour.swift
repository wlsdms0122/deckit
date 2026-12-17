//
//  TokenColour.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A colour of the token, each channel from 0 to 1 in sRGB.
public struct TokenColour: Equatable, Sendable {
    // MARK: - Property
    public let red: Double
    public let green: Double
    public let blue: Double
    public let opacity: Double

    public var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    // MARK: - Initializer
    public init(red: Double, green: Double, blue: Double, opacity: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }
}
