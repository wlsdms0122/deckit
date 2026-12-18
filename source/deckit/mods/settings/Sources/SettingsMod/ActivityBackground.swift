//
//  ActivityBackground.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import DeckitKit

// A mod whose manifest asks to run in the background, as the Activity section lists it: its name and its reason.
struct ActivityBackground: Identifiable, Equatable {
    // MARK: - Property
    let id: String
    let name: String
    let reason: String

    // MARK: - Public
    // The mods of `list`, as `deckit.mods.list()` answers it, that ask to run in the background, in its order.
    static func backgrounds(_ list: Value?) -> [ActivityBackground] {
        guard case let .array(mods)? = list else { return [] }
        return mods.compactMap { entry in
            guard
                let id = entry.member("id")?.string,
                let reason = entry.member("mod")?.member("background")?.string
            else { return nil }
            return ActivityBackground(id: id, name: entry.member("mod")?.member("name")?.string ?? id, reason: reason)
        }
    }
}
