//
//  KeyboardShortcut.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A shortcut the Keyboard section draws, as the web's: one of the app's own keys or one a mod declares, its keys now
// and by default, and what keeps it from running, each issue in words.
@MainActor
struct KeyboardShortcut: Equatable, Sendable, Identifiable {
    // MARK: - Property
    let id: String
    // The mod that declares it, nil for the app's own.
    let mod: KeyboardMod?
    let command: String
    let title: String
    // Where it runs, in words: "Everywhere", "In Deckit", or none.
    let scope: String
    let keystroke: Keystroke?
    let defaultKeystroke: Keystroke?
    let issues: [String]

    var isChanged: Bool {
        keystroke != defaultKeystroke
    }

    // The keys in words, "None" where it has none.
    var chord: String {
        keystroke.map(DeckitKeyRecorder.words) ?? "None"
    }

    var defaultChord: String {
        defaultKeystroke.map(DeckitKeyRecorder.words) ?? "none"
    }
}
