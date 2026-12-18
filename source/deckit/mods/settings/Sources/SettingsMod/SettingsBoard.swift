//
//  SettingsBoard.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// What Settings' window draws: the section scrolled to, each section's state, and a toast.
@MainActor
final class SettingsBoard: ObservableObject {
    // MARK: - Property
    @Published var current = SettingsSection.mods.rawValue
    @Published var general = GeneralFonts(families: [], text: nil, size: 14)
    @Published var keyboard = KeyboardKeys(shortcuts: [])
    @Published var mods: [ModRow] = []
    // The ids of the mods whose rows are open.
    @Published var opened: Set<String> = []
    // What each opened mod has where deck keeps it, by its id, read as its row opens.
    @Published var usages: [String: ModUsage] = [:]
    @Published var toast: String?
    // The app's keys, a key cell records through.
    var keys: ShellKeys?
    // Heard as the person sets the fonts in the General section.
    var onFonts: (TextFonts) -> Void = { _ in }
    // Heard as the person records a shortcut's keys, nil where cleared, and as the person sets one back.
    var onKey: (KeyboardShortcut, Keystroke?) -> Void = { _, _ in }
    var onReset: (KeyboardShortcut) -> Void = { _ in }
    // Heard as the person restarts a mod from its row.
    var onRestart: (ModRow) -> Void = { _ in }
    // Heard as the person opens a mod's row.
    var onOpen: (ModRow) -> Void = { _ in }
}
