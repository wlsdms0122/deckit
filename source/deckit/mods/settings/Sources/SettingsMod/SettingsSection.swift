//
//  SettingsSection.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A section of Settings' window, in the order the window lays them, with its title and its glyph in the sidebar.
enum SettingsSection: String, CaseIterable, Sendable {
    case mods
    case activity
    case general
    case modSettings = "mod-settings"
    case urlSchemes = "url-schemes"
    case interfaces
    case keyboard

    // MARK: - Property
    var title: String {
        switch self {
        case .mods: "Mods"
        case .activity: "Activity"
        case .general: "General"
        case .modSettings: "Mod Settings"
        case .urlSchemes: "URL Schemes"
        case .interfaces: "Interfaces"
        case .keyboard: "Keyboard"
        }
    }

    var glyph: String {
        switch self {
        case .mods: "puzzle"
        case .activity: "server"
        case .general: "sliders"
        case .modSettings: "gear"
        case .urlSchemes: "link"
        case .interfaces: "layers"
        case .keyboard: "keyboard"
        }
    }

    var contents: ContentsSection {
        ContentsSection(id: rawValue, title: title, glyph: glyph)
    }
}
