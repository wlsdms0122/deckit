//
//  ModUsageCount.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

// How many of a kind of file a mod has in a place, as `deckit.mods.usage` counts them: whether the count stopped
// short of all, and whether hidden ones are there too.
struct ModUsageCount: Equatable {
    // MARK: - Property
    let count: Int
    var isCapped = false
    var isHidden = false
}
