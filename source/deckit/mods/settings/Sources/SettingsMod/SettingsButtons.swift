//
//  SettingsButtons.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// What each mod connected by `settings/buttons` set with `setButtons`, by the mod's id, until its connection ends.
@MainActor
final class SettingsButtons {
    // MARK: - Property
    private(set) var byMod: [String: Value] = [:]
    // Heard each time a mod's buttons change.
    var onChange: () -> Void = {}

    // MARK: - Public
    func set(_ buttons: Value, of mod: String) {
        byMod[mod] = buttons
        onChange()
    }

    func remove(of mod: String) {
        byMod[mod] = nil
        onChange()
    }
}
