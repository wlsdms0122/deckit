//
//  SchemeCard.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import DeckitKit

// A scheme's card in the URL Schemes section, as the web's: the mods that open its addresses in the turn they are
// offered one, then what opens it outside the app, and the menu that chooses what opens it: a mod first, outside the
// app at once, or the mods in turn.
struct SchemeCard: Equatable, Identifiable {
    // MARK: - Property
    // The menu's values beside a mod's id, which none is.
    static let automatic = ""
    static let system = "\u{0}system"
    private static let appName = "Deckit"
    private static let defaultAnswers = [
        "browser": "Opens in the system browser",
        "file": "Opens in the system's app for the file"
    ]

    // The scheme.
    let id: String
    let name: String
    let description: String
    let choices: [PartChoice<String>]
    // The value of `choices` chosen.
    let chosen: String
    let rows: [HandlerRow]
    // What opens it once every mod passes, or at once where chosen.
    let defaultRow: HandlerRow

    // MARK: - Public
    // A card for each scheme of `listed`, as `deckit/urls` `list()` answers it.
    static func cards(_ listed: Value?) -> [SchemeCard] {
        guard case let .array(schemes)? = listed?.member("schemes") else { return [] }
        return schemes.compactMap(card)
    }

    // The menu's `value` as `deckit/urls` `choose` takes it.
    static func choice(_ value: String) -> Value {
        switch value {
        case automatic: .null
        case system: .object(["system": .bool(true)])
        default: .object(["mod": .string(value)])
        }
    }

    // MARK: - Private
    private static func card(_ scheme: Value) -> SchemeCard? {
        guard let id = scheme.member("scheme")?.string else { return nil }
        let mods: [Value] = if case let .array(mods)? = scheme.member("mods") { mods } else { [] }
        let chosen = scheme.member("chosen")
        let isOutside = chosen?.member("system") == .bool(true)
        let chosenMod = chosen?.member("mod")?.string
        let system = scheme.member("system")?.string
        let firstName = mods.first.map(name)
        let automaticLabel = if let firstName, chosenMod == nil { "Automatic: \(firstName)" } else { "Automatic" }
        let choices = [PartChoice(automatic, label: automaticLabel)]
            + mods.map { entry in PartChoice(identifier(entry), label: "\(name(entry)) first") }
            + (system == nil ? [] : [PartChoice(Self.system, label: "Outside the app")])
        return SchemeCard(
            id: id,
            name: ModOpening.schemeName(id),
            description: description(id),
            choices: choices,
            chosen: isOutside ? Self.system : chosenMod ?? automatic,
            rows: mods.enumerated().map { index, entry in row(entry, at: index, isOutside: isOutside) },
            defaultRow: defaultRow(system.flatMap { system in defaultAnswers[system] }, isOutside: isOutside)
        )
    }

    private static func row(_ entry: Value, at index: Int, isOutside: Bool) -> HandlerRow {
        let name = name(entry)
        let patterns: [Value] = if case let .array(patterns)? = entry.member("patterns") { patterns } else { [] }
        let help = if isOutside {
            "\(name) is offered none of these while they open outside \(appName)"
        } else if index == 0 {
            "\(name) is offered an address first, where its patterns take it"
        } else {
            "\(name) is offered an address in this place, where its patterns take it"
        }
        return HandlerRow(
            id: identifier(entry),
            position: isOutside ? HandlerRow.noPosition : String(index + 1),
            label: name,
            trailing: patterns.compactMap(\.string).map(patternText).joined(separator: ", "),
            isMuted: isOutside,
            help: help
        )
    }

    private static func defaultRow(_ answer: String?, isOutside: Bool) -> HandlerRow {
        let help = if answer == nil {
            "\(appName) has no answer of its own here: when every mod passes, the address is not opened."
        } else if isOutside {
            "You chose this: every address of it opens outside \(appName), offered to no mod."
        } else {
            "\(appName)'s own answer, when every mod passes."
        }
        return HandlerRow(
            id: system,
            position: isOutside ? "1" : HandlerRow.noPosition,
            label: answer ?? "Nothing opens it",
            isMuted: !isOutside,
            help: help
        )
    }

    private static func identifier(_ entry: Value) -> String {
        entry.member("mod")?.member("id")?.string ?? ""
    }

    private static func name(_ entry: Value) -> String {
        entry.member("mod")?.member("name")?.string ?? identifier(entry)
    }

    // A pattern as a person reads it: `*` every address, `<scheme>:*` every one of the scheme.
    private static func patternText(_ pattern: String) -> String {
        if pattern == "*" { return "every address" }
        let scheme = pattern.dropLast(2)
        let isWhole = pattern.hasSuffix(":*") && !scheme.isEmpty && !scheme.contains(":")
        return isWhole ? String(pattern.dropLast()) : pattern
    }

    private static func description(_ scheme: String) -> String {
        switch scheme {
        case "*": "An address whose scheme no mod names, for the mods that take every scheme."
        case "http", "https": "A web address: a link clicked in a mod, or a page asking for a new window."
        case "file": "A file on this computer, such as a row in a file list."
        default: "An address that starts with \(scheme):, which a mod named."
        }
    }
}
