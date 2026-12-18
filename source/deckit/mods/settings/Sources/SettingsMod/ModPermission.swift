//
//  ModPermission.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A permission a mod's manifest asks for, as the web's permission list draws it: its name, its id, why the mod asks,
// and whether the app gives it.
struct ModPermission: Identifiable, Equatable {
    // MARK: - Property
    // Said under a permission the app does not give.
    static let unusable = "This app does not give it, so the mod runs without it."

    let id: String
    let name: String
    let reason: String
    let isUsable: Bool

    // MARK: - Public
    // The permissions of `deckit.mods.list()`'s manifest `permissions`; one with no id is left out.
    static func permissions(_ list: Value?) -> [ModPermission] {
        guard case let .array(each)? = list else { return [] }
        return each.compactMap { permission in
            guard let id = permission.member("id")?.string else { return nil }
            return ModPermission(
                id: id,
                name: permission.member("name")?.string ?? "",
                reason: permission.member("reason")?.string ?? "",
                isUsable: permission.member("usable") != .bool(false)
            )
        }
    }
}
