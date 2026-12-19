//
//  SwitcherTone.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The state an action says by name, one scale for every readout: `info` where it names none or another. How each
// looks on a row: its glyph's colour, the wash of a Now row and the colour that row breathes when it asks for
// attention. Only `alert` washes the row and `info` has no colour, so a colour still means something.
enum SwitcherTone: String, Equatable {
    case info
    case ok
    case warn
    case alert

    // MARK: - Public
    // The colour of a row's glyph in `look`, none where it keeps the row's own.
    func glyph(in look: TokenLook) -> TokenColour? {
        switch self {
        case .info: nil
        case .ok: look.okInk
        case .warn: look.warnInk
        case .alert: look.alertInk
        }
    }

    // The ground of a Now row in `look`, none where it keeps the row's fill.
    func wash(in look: TokenLook) -> TokenColour? {
        self == .alert ? Self.mixed(look.alert, 0.1) : nil
    }

    // The colour a Now row breathes at its peak in `look`.
    func peak(in look: TokenLook) -> TokenColour {
        switch self {
        case .info: look.selected
        case .ok: Self.mixed(look.ok, 0.2)
        case .warn: Self.mixed(look.warn, 0.2)
        case .alert: Self.mixed(look.alert, 0.24)
        }
    }

    // MARK: - Private
    // `colour` at `share` over nothing, as CSS mixes it with transparent.
    private static func mixed(_ colour: TokenColour, _ share: Double) -> TokenColour {
        TokenColour(red: colour.red, green: colour.green, blue: colour.blue, opacity: colour.opacity * share)
    }
}
