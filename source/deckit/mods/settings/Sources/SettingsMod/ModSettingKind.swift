//
//  ModSettingKind.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import Foundation

// The control a mod's setting is drawn with, as the web's Mod Settings picks it.
enum ModSettingKind: Equatable {
    case toggle
    // A few short choices side by side.
    case segmented
    case select
    case stepper
    case field
    // A button a mod set, which runs its value.
    case button
}
