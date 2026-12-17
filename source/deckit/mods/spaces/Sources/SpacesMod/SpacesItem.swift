//
//  SpacesItem.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import DeckitKit

// What the mod sets of its item in the status bar: the name of the space here.
struct SpacesItem: Equatable {
    // MARK: - Property
    let label: String
    let tone: String

    // What the status bar takes of a declared item: its name, icon and command stand as the manifest declares them.
    var value: Value {
        .object([
            "label": .string(label),
            "count": .null,
            "tone": .string(tone)
        ])
    }
}
