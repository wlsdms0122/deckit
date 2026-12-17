//
//  SeatItem.swift
//  SeatsMod
//
//  Created by JSilver on 12/17/26.
//

import DeckitKit

// The Seats mod's item in the status bar: what it is called, the glyph it shows, the command a press runs, its label,
// its count and its tone.
struct SeatItem: Equatable {
    // MARK: - Property
    let name: String
    let icon: String
    let command: String
    let label: String
    let count: Int
    let tone: String

    // The item as the status bar takes it.
    var value: Value {
        .object([
            "name": .string(name),
            "icon": .string(icon),
            "command": .string(command),
            "label": .string(label),
            "count": .number(Double(count)),
            "tone": .string(tone)
        ])
    }
}
