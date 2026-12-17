//
//  TokenLook.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// The token's colours in one look, dark or light: text, secondary text, the washes under the pointer and of a chosen
// row (in the accent's tint in the list with the keys), the focus ring, the background, and the seats' colours by
// name.
public struct TokenLook: Equatable, Sendable {
    // MARK: - Property
    public let text: TokenColour
    public let muted: TokenColour
    public let hover: TokenColour
    public let selected: TokenColour
    public let selectedFocused: TokenColour
    public let focus: TokenColour
    public let background: TokenColour
    public let seats: [String: TokenColour]

    // MARK: - Initializer
    public init(
        text: TokenColour,
        muted: TokenColour,
        hover: TokenColour,
        selected: TokenColour,
        selectedFocused: TokenColour,
        focus: TokenColour,
        background: TokenColour,
        seats: [String: TokenColour]
    ) {
        self.text = text
        self.muted = muted
        self.hover = hover
        self.selected = selected
        self.selectedFocused = selectedFocused
        self.focus = focus
        self.background = background
        self.seats = seats
    }
}
