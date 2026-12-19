//
//  KeyboardKeys.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// What the Keyboard section shows, as the web's: the app's keys first, then each key the keymap lists, a card for the
// app and one for each mod in the order first listed, and how many shortcuts have an issue.
@MainActor
struct KeyboardKeys: Equatable, Sendable {
    // MARK: - Property
    static let appName = "Deckit"
    static let description = "Click a shortcut to record a new one: Esc cancels, ⌫ clears it. Of shortcuts on one "
        + "chord, the first listed runs. A change onto a chord another uses in the same places is not applied until "
        + "that chord is free."
    private static let appCard = "\u{0}app"

    let shortcuts: [KeyboardShortcut]

    var cards: [KeyboardCard] {
        var order: [String] = []
        for shortcut in shortcuts where !order.contains(Self.card(of: shortcut)) {
            order.append(Self.card(of: shortcut))
        }
        return order.map { id in
            let held = shortcuts.filter { Self.card(of: $0) == id }
            return KeyboardCard(id: id, name: held.first?.mod?.name ?? Self.appName, shortcuts: held)
        }
    }

    // "2 conflicts", nil where none has an issue.
    var conflicts: String? {
        let count = shortcuts.filter { !$0.issues.isEmpty }.count
        return count == 0 ? nil : "\(count) conflict\(count == 1 ? "" : "s")"
    }

    // MARK: - Initializer
    init(shortcuts: [KeyboardShortcut]) {
        self.shortcuts = shortcuts
    }

    // The app's `own` keys and the keymap's `listed` answer, `{ keys, refused }`.
    init(own: [ShellKey], listed: Value?) {
        let app = own.map { key in
            KeyboardShortcut(
                id: "shell\u{0}\(key.id)",
                mod: nil,
                command: key.id,
                title: key.name,
                scope: "In \(Self.appName)",
                keystroke: key.keystroke,
                defaultKeystroke: key.defaultKeystroke,
                issues: []
            )
        }
        let declared = Self.array(listed?.member("keys")).map { Self.shortcut($0, app: own) }
        self.init(shortcuts: app + declared)
    }

    // MARK: - Public
    static func keystroke(_ value: Value?) -> Keystroke? {
        guard let code = value?.member("code")?.string else { return nil }
        let held = { (name: String) -> Bool in
            if case .bool(true)? = value?.member(name) { return true }
            return false
        }
        return Keystroke(
            code: code,
            meta: held("meta"),
            control: held("control"),
            alt: held("alt"),
            shift: held("shift")
        )
    }

    static func value(_ keystroke: Keystroke?) -> Value {
        guard let keystroke else { return .null }
        return .object([
            "code": .string(keystroke.code),
            "meta": .bool(keystroke.meta),
            "control": .bool(keystroke.control),
            "alt": .bool(keystroke.alt),
            "shift": .bool(keystroke.shift)
        ])
    }

    // MARK: - Private
    private static func card(of shortcut: KeyboardShortcut) -> String {
        shortcut.mod?.id ?? appCard
    }

    private static func array(_ value: Value?) -> [Value] {
        guard case let .array(values)? = value else { return [] }
        return values
    }

    private static func mod(_ value: Value?) -> KeyboardMod? {
        guard let id = value?.member("id")?.string else { return nil }
        return KeyboardMod(id: id, name: value?.member("name")?.string ?? id)
    }

    private static func shortcut(_ key: Value, app: [ShellKey]) -> KeyboardShortcut {
        let mod = mod(key.member("mod"))
        let command = key.member("command")?.string ?? ""
        let scopes = ["global": "Everywhere", "app": "In \(appName)"]
        let keystroke = keystroke(key.member("keystroke"))
        let chord = key.member("chord")?.string ?? keystroke.map(DeckitKeyRecorder.words) ?? ""
        return KeyboardShortcut(
            id: "\(mod?.id ?? "")\u{0}\(command)",
            mod: mod,
            command: command,
            title: key.member("title")?.string ?? command,
            scope: scopes[key.member("scope")?.string ?? ""] ?? "",
            keystroke: keystroke,
            defaultKeystroke: Self.keystroke(key.member("defaultKeystroke")),
            issues: array(key.member("issues")).map { each in
                issue(of: each, mod: mod, chord: chord, keystroke: keystroke, app)
            }
        )
    }

    // An issue in words, as the web's: the shortcut another holds named by its title, its mod's name before it where
    // it is another mod's.
    private static func issue(
        of issue: Value,
        mod: KeyboardMod?,
        chord: String,
        keystroke: Keystroke?,
        _ app: [ShellKey]
    ) -> String {
        let other = issue.member("other")
        let otherMod = Self.mod(other?.member("mod"))
        let otherTitle = other?.member("title")?.string ?? ""
        var name = ""
        if let otherMod {
            name = otherMod.id == mod?.id ? otherTitle : "\(otherMod.name) \(otherTitle)"
        }
        switch issue.member("kind")?.string {
        case "held":
            return "Not applied: \(chord) is already \(name)"
        case "shadowed":
            return "Never runs: \(chord) is \(name)"
        case "taken":
            let appKey = app.first { $0.keystroke != nil && $0.keystroke == keystroke }
            return "Never runs: \(chord) is \(appKey.map { "\(appName)'s \($0.name)" } ?? "taken by another mod")"
        case "unavailable":
            return "In the app only: the system does not give \(chord)"
        default:
            return issue.member("message")?.string ?? ""
        }
    }
}
