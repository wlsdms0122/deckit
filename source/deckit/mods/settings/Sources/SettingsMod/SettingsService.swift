//
//  SettingsService.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// A system service Settings draws and changes, each held by its interface while it is connected.
enum SettingsService: String, CaseIterable, Sendable {
    case keys
    case urls
    case configuration
    case commands
    case packages

    // MARK: - Property
    var interface: String { "deckit/\(rawValue)" }
}
