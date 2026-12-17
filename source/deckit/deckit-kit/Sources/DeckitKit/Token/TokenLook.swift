//
//  TokenLook.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// The token's colours in one look, dark or light: text, secondary text, the washes under the pointer and of a chosen
// row (in the accent's tint in the list with the keys), the focus ring, the background, a floating card's `elevated`
// and the strength `glass` it lays that at over the material under it, and the seats' colours by name.
public struct TokenLook: Equatable, Sendable {
    // MARK: - Property
    public let text: TokenColour
    public let muted: TokenColour
    public let hover: TokenColour
    public let selected: TokenColour
    public let selectedFocused: TokenColour
    public let focus: TokenColour
    public let background: TokenColour
    public let elevated: TokenColour
    public let glass: Double
    public let seats: [String: TokenColour]

    // `elevated` at the strength `glass`, what a card drawn as glass lays over the material under it.
    public var glassColour: TokenColour {
        TokenColour(red: elevated.red, green: elevated.green, blue: elevated.blue, opacity: elevated.opacity * glass)
    }

    // MARK: - Initializer
    public init(
        text: TokenColour,
        muted: TokenColour,
        hover: TokenColour,
        selected: TokenColour,
        selectedFocused: TokenColour,
        focus: TokenColour,
        background: TokenColour,
        elevated: TokenColour,
        glass: Double,
        seats: [String: TokenColour]
    ) {
        self.text = text
        self.muted = muted
        self.hover = hover
        self.selected = selected
        self.selectedFocused = selectedFocused
        self.focus = focus
        self.background = background
        self.elevated = elevated
        self.glass = glass
        self.seats = seats
    }
}
