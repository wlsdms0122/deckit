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

    // The item as the status bar takes it.
    var value: Value {
        .object([
            "name": .string(SpacesModel.name),
            "icon": .string(SpacesModel.icon),
            "command": .string(SpacesModel.command),
            "label": .string(label),
            "count": .null,
            "tone": .string(tone)
        ])
    }
}
