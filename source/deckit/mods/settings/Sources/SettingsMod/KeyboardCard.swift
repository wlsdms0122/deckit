//
//  KeyboardCard.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

// A card of the Keyboard section: the app's shortcuts, or one mod's, under its name.
struct KeyboardCard: Equatable, Sendable, Identifiable {
    // MARK: - Property
    let id: String
    let name: String
    let shortcuts: [KeyboardShortcut]
}
