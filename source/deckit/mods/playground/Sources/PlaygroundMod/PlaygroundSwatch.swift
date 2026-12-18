//
//  PlaygroundSwatch.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A colour of a look by its token's `name`.
struct PlaygroundSwatch: Equatable, Identifiable, Sendable {
    // MARK: - Property
    let name: String
    let colour: TokenColour

    var id: String { name }

    // MARK: - Public
    // Every tone of `look`, in the order the look lists them.
    static func tones(of look: TokenLook) -> [PlaygroundSwatch] {
        [
            PlaygroundSwatch(name: "text", colour: look.text),
            PlaygroundSwatch(name: "muted", colour: look.muted),
            PlaygroundSwatch(name: "hover", colour: look.hover),
            PlaygroundSwatch(name: "selected", colour: look.selected),
            PlaygroundSwatch(name: "selectedFocused", colour: look.selectedFocused),
            PlaygroundSwatch(name: "focus", colour: look.focus),
            PlaygroundSwatch(name: "background", colour: look.background),
            PlaygroundSwatch(name: "elevated", colour: look.elevated),
            PlaygroundSwatch(name: "fill", colour: look.fill),
            PlaygroundSwatch(name: "ok", colour: look.ok),
            PlaygroundSwatch(name: "warn", colour: look.warn),
            PlaygroundSwatch(name: "alert", colour: look.alert),
            PlaygroundSwatch(name: "okInk", colour: look.okInk),
            PlaygroundSwatch(name: "warnInk", colour: look.warnInk),
            PlaygroundSwatch(name: "alertInk", colour: look.alertInk)
        ]
    }

    // The colour of each seat in `look`, in the kit's seat order.
    static func seats(of look: TokenLook) -> [PlaygroundSwatch] {
        DeckitToken.seatColours.compactMap { name in
            look.seats[name].map { PlaygroundSwatch(name: name, colour: $0) }
        }
    }
}
