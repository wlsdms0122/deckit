//
//  ModSettingsGroup.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import DeckitKit

// A mod's card in the Mod Settings section: its name over its settings and the buttons it set.
struct ModSettingsGroup: Identifiable, Equatable {
    // MARK: - Property
    // The mod's id.
    let id: String
    let name: String
    let settings: [ModSetting]

    // MARK: - Public
    // Each mod's settings as `deckit/configuration` lists them, `{ mods: [{ mod, items: [{ entry, value }] }] }`.
    static func groups(_ listed: Value?, fonts: InstalledFonts, textSize: Double) -> [ModSettingsGroup] {
        guard case let .array(mods)? = listed?.member("mods") else { return [] }
        return mods.compactMap { listing in
            guard let id = listing.member("mod")?.member("id")?.string else { return nil }
            guard case let .array(items)? = listing.member("items") else { return nil }
            let settings = items.map { item in
                ModSetting(
                    entry: item.member("entry") ?? .null,
                    value: item.member("value") ?? .null,
                    fonts: fonts,
                    textSize: textSize
                )
            }
            let name = listing.member("mod")?.member("name")?.string ?? id
            return ModSettingsGroup(id: id, name: name, settings: settings)
        }
    }

    // `groups` with the buttons each mod set, by its id, as the web's: each button follows the setting it names, in
    // the order its mod gave them, and the rest end the card. A mod with buttons and no settings has a card of its own,
    // named by `nameOf`.
    static func groups(
        _ groups: [ModSettingsGroup],
        buttons: [String: [ModSetting]],
        nameOf: (String) -> String
    ) -> [ModSettingsGroup] {
        var all = groups
        for (mod, given) in buttons.sorted(by: { $0.key < $1.key }) where !given.isEmpty {
            let at = all.firstIndex { group in group.id == mod }
            let settings = at.map { all[$0].settings } ?? []
            let keys = Set(settings.map(\.id))
            let placed = settings.flatMap { setting in
                [setting] + given.filter { button in button.after == setting.id }
            }
            let group = ModSettingsGroup(
                id: mod,
                name: at.map { all[$0].name } ?? nameOf(mod),
                settings: placed + given.filter { button in !keys.contains(button.after) }
            )
            if let at { all[at] = group } else { all.append(group) }
        }
        return all
    }
}
