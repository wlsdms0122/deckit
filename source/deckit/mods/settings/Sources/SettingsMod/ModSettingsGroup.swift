//
//  ModSettingsGroup.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import DeckitKit

// A mod's card in the Mod Settings section: its name over its settings.
struct ModSettingsGroup: Identifiable, Equatable {
    // MARK: - Property
    // The mod's id.
    let id: String
    let name: String
    let settings: [ModSetting]

    // MARK: - Public
    // Each mod's settings as `deckit/configuration` lists them, `{ mods: [{ mod, items: [{ entry, value }] }] }`.
    static func groups(_ listed: Value?, families: [String], textSize: Double) -> [ModSettingsGroup] {
        guard case let .array(mods)? = listed?.member("mods") else { return [] }
        return mods.compactMap { listing in
            guard let id = listing.member("mod")?.member("id")?.string else { return nil }
            guard case let .array(items)? = listing.member("items") else { return nil }
            let settings = items.map { item in
                ModSetting(
                    entry: item.member("entry") ?? .null,
                    value: item.member("value") ?? .null,
                    families: families,
                    textSize: textSize
                )
            }
            let name = listing.member("mod")?.member("name")?.string ?? id
            return ModSettingsGroup(id: id, name: name, settings: settings)
        }
    }
}
