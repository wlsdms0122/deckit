//
//  SettingsBoard.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// What Settings' window draws: the section scrolled to, each section's state, and its toasts.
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
    @Published var toasts = ToastStack()
    // Each mod's settings, and what is said over them where none is or they could not be read.
    @Published var modSettings: [ModSettingsGroup] = []
    @Published var modSettingsMessage = ""
    // What each setting's row says under it, by `ModSettingAnswer.key`, until its next change.
    @Published var modSettingAnswers: [String: ModSettingAnswer] = [:]
    // The mod whose card is marked for a moment, as `show-settings-of` goes to it.
    @Published var markedMod: String?
    // Each scheme's card and each interface's, with why the last choice made on one was refused, by its id.
    @Published var schemes: [SchemeCard] = []
    @Published var schemeRefusals: [String: String] = [:]
    @Published var interfaces: [InterfaceCard] = []
    @Published var interfaceRefusals: [String: String] = [:]
    // The mods running now and those that ask to run in the background, with why deckit refused what was last asked
    // of a running one, by its id.
    @Published var runs: [ActivityRun] = []
    @Published var backgrounds: [ActivityBackground] = []
    var runRefusals: [String: String] = [:]
    // What the mods picked last that could not install need, over the list; empty where none does.
    @Published var unmet = ""
    // What is asked before the mods picked install, and the mods it installs.
    @Published var question: ModInstallQuestion?
    var installing: ModInstall?
    // What is asked before a mod is removed.
    @Published var removal: ModRemoval?
    // The files dropped on the Mods section.
    var files: ShellFiles?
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
    // Heard as the person asks to choose folders to install, drops folders, and agrees to install what was asked.
    var onChoose: () -> Void = {}
    var onDrop: ([String]) -> Void = { _ in }
    var onInstall: (ModInstall) -> Void = { _ in }
    // Heard as the person asks to remove a mod, and as they agree, `true` where what it stored goes too.
    var onAskRemove: (ModRow) -> Void = { _ in }
    var onRemove: (ModRemoval, Bool) -> Void = { _, _ in }
    // Heard as the person sets a mod's setting: the mod's id, the setting's key and its value, none where unset.
    var onModSetting: (String, String, Value) -> Void = { _, _, _ in }
    // Heard as the person presses a button a mod set: the mod's id and the button.
    var onModButton: (String, ModSetting) -> Void = { _, _ in }
    // Heard as the person chooses what opens a scheme: the scheme and the value of its card's menu.
    var onChooseScheme: (String, String) -> Void = { _, _ in }
    // Heard as the person pins an interface's owner: the interface and the provider's id, `InterfaceCard.automatic`
    // where the pin is cleared.
    var onPin: (String, String) -> Void = { _, _ in }
    // Heard as the person restarts or quits a mod from its row in the Activity section.
    var onRelaunch: (ActivityRun) -> Void = { _ in }
    var onQuit: (ActivityRun) -> Void = { _ in }

    // MARK: - Public
    // `failure` told as the newest toast.
    func fail(_ failure: String) {
        toasts.tell(failure, kind: .failure)
    }
}
