//
//  SwitcherAction.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// An action a mod gives the Switcher: set through `switcher/actions`, run by handing its value back to the mod, or
// declared in its manifest, run as its command through deckit/commands.
struct SwitcherAction: Equatable {
    // MARK: - Property
    let mod: String
    let label: String
    let hint: String
    let keywords: [String]
    // The group it is listed under in its mod's section, none where empty.
    let group: String
    let tone: SwitcherTone
    let value: Value
    let command: String
    let args: Value
    // A `search` answer listed below the ranked list.
    let isFallback: Bool

    // MARK: - Public
    // An action a mod set, none where it has no label.
    static func given(_ action: Value, of mod: String) -> SwitcherAction? {
        read(action, of: mod, command: "", args: .null)
    }

    // An action a mod declared, none where it has no label.
    static func declared(_ entry: Value, of mod: String) -> SwitcherAction? {
        let command = entry.member("command")?.string ?? ""
        return read(
            entry,
            of: mod,
            command: command,
            args: command.isEmpty ? .null : entry.member("args") ?? .object([:])
        )
    }

    // MARK: - Private
    private static func read(_ action: Value, of mod: String, command: String, args: Value) -> SwitcherAction? {
        guard let label = action.member("label")?.string, !label.isEmpty else { return nil }
        var keywords: [String] = []
        if case let .array(words)? = action.member("keywords") {
            keywords = words.compactMap(\.string)
        }
        return SwitcherAction(
            mod: mod,
            label: label,
            hint: action.member("hint")?.string ?? "",
            keywords: keywords,
            group: action.member("group")?.string ?? "",
            tone: action.member("tone")?.string.flatMap(SwitcherTone.init(rawValue:)) ?? .info,
            value: command.isEmpty ? action.member("value") ?? .null : .null,
            command: command,
            args: args,
            isFallback: action.member("fallback") == .bool(true)
        )
    }
}
