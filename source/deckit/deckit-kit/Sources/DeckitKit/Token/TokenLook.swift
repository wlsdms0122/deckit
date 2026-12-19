//
//  TokenLook.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// The token's colours in one look, dark or light: text, secondary text, the washes under the pointer and of a chosen
// row (in the accent's tint in the list with the keys), the focus ring, the background, a floating card's `elevated`
// and the strength `glass` it lays that at over the material under it, the `fill` a control rests on, the tones'
// fills (`ok`, `warn`, `alert`) and their inks, the colour each is written in over the background, and the seats'
// colours by name.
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
    public let fill: TokenColour
    public let ok: TokenColour
    public let warn: TokenColour
    public let alert: TokenColour
    public let okInk: TokenColour
    public let warnInk: TokenColour
    public let alertInk: TokenColour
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
        fill: TokenColour,
        ok: TokenColour,
        warn: TokenColour,
        alert: TokenColour,
        okInk: TokenColour,
        warnInk: TokenColour,
        alertInk: TokenColour,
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
        self.fill = fill
        self.ok = ok
        self.warn = warn
        self.alert = alert
        self.okInk = okInk
        self.warnInk = warnInk
        self.alertInk = alertInk
        self.glass = glass
        self.seats = seats
    }
}
