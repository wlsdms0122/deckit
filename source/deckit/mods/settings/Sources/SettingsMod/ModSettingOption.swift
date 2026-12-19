//
//  ModSettingOption.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import DeckitKit

// A choice of a mod's setting: the value kept and the label shown.
struct ModSettingOption: Equatable {
    // MARK: - Property
    let value: Value
    let label: String
}
