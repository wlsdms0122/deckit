//
//  ModInstallQuestion.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

// What the Mods section asks before mods install: its title, what they replace, the mods that depend on others or ask
// for permissions, and the word that installs them.
struct ModInstallQuestion: Identifiable, Equatable {
    // MARK: - Property
    let title: String
    let message: String
    let asking: [ModInstallPlan]
    let confirm: String

    var id: String {
        asking.map(\.folder).joined(separator: "\n") + title
    }

    // The note on what a mod reaches is shown.
    var hasNote: Bool {
        asking.contains { plan in !plan.permissions.isEmpty || plan.isBackground }
    }
}
