//
//  ModRemoval.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

// What the Mods section asks before a mod is removed, as the web's `askRemove`: its title, what is kept, and whether
// it can be removed with what it stored.
struct ModRemoval: Equatable {
    // MARK: - Property
    // The id of the mod removed.
    let id: String
    let name: String
    let title: String
    let message: [String]
    // It has something stored, so it can be removed with it.
    let hasData: Bool

    // MARK: - Initializer
    // The removal of the mod of `id` named `name` whose usage is `usage`.
    init(id: String, name: String, usage: ModUsage) {
        self.id = id
        self.name = name
        title = "Remove \(name)?"
        hasData = !usage.parts.isEmpty
        message = [
            hasData
                ? "This deletes the mod's code. Its \(usage.parts.listText) will be kept unless you say otherwise: "
                    + "keeping them means a reinstall picks up where you left off."
                : "This deletes the mod's code. It has nothing stored.",
            "To bring it back, install its folder again with Install Mod."
        ]
    }

    // MARK: - Public
    // The toast once the mod named `name` is removed, `erased` whether what it stored went with it.
    static func removed(_ name: String, erased: Bool) -> String {
        "Removed \(name)\(erased ? " and its data" : "")."
    }
}
