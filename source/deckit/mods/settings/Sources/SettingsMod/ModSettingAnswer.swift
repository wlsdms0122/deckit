//
//  ModSettingAnswer.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import Foundation

// What a setting's row says under it: a change refused, or what a button's run answered.
struct ModSettingAnswer: Equatable {
    // MARK: - Property
    let text: String
    let isFailed: Bool

    // MARK: - Public
    // The row of the setting `key` of the mod `mod`.
    static func key(_ mod: String, _ key: String) -> String {
        "\(mod)\u{0}\(key)"
    }

    // A change refused for `message`, as the web's says it.
    static func refused(_ message: String) -> ModSettingAnswer {
        let reason = message.hasSuffix(".") ? String(message.dropLast()) : message
        return ModSettingAnswer(text: "Not changed: \(reason).", isFailed: true)
    }
}
