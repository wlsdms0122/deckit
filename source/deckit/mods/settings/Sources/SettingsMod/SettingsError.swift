//
//  SettingsError.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// What Settings fails with, said in `message`.
struct SettingsError: LocalizedError {
    // MARK: - Property
    let message: String

    var errorDescription: String? { message }
}
