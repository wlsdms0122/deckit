//
//  KeyboardKeysTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

@MainActor
struct KeyboardKeysTests {
    // MARK: - Public
    @Test("the app's keys come first in its own card, each mod's keys in a card under the mod's name")
    func cards() {
        let keys = KeyboardKeys(own: [Self.reload], listed: Self.listed([Self.key("notes", "new", issues: [])]))
        #expect(keys.cards.map(\.name) == ["Deckit", "Notes"])
        #expect(keys.cards.first?.shortcuts.first?.scope == "In Deckit")
        #expect(keys.shortcuts.last?.scope == "Everywhere")
        #expect(keys.shortcuts.last?.chord == "⌘N")
        #expect(keys.conflicts == nil)
    }

    @Test("issues read in words, a key taken by the app named by its title, and counted as conflicts")
    func issues() {
        let held: Value = .object([
            "kind": .string("held"),
            "other": .object(["mod": Self.mod("notes"), "title": .string("Open")])
        ])
        let taken: Value = .object(["kind": .string("taken")])
        let listed = Self.listed([Self.key("notes", "new", issues: [held]), Self.key("files", "new", issues: [taken])])
        let keys = KeyboardKeys(own: [Self.reload], listed: listed)
        #expect(keys.shortcuts[1].issues == ["Not applied: ⌘N is already Open"])
        #expect(keys.conflicts == "2 conflicts")
        let app = KeyboardKeys(own: [Self.newKey], listed: Self.listed([Self.key("files", "new", issues: [taken])]))
        #expect(app.shortcuts[1].issues == ["Never runs: ⌘N is Deckit's New Window"])
    }

    @Test("a key changed from its default can be set back, and a keystroke goes to the keymap as it was read")
    func changed() {
        let keystroke = Keystroke(code: "KeyR", meta: true, shift: true)
        let key = ShellKey(
            id: "reload",
            name: "Reload",
            defaultKeystroke: Keystroke(code: "KeyR"),
            keystroke: keystroke
        )
        let keys = KeyboardKeys(own: [key], listed: nil)
        #expect(keys.shortcuts.first?.isChanged == true)
        #expect(keys.shortcuts.first?.defaultChord == "R")
        #expect(KeyboardKeys.keystroke(KeyboardKeys.value(keystroke)) == keystroke)
        #expect(KeyboardKeys.value(nil) == .null)
    }

    // MARK: - Private
    private static let reload = ShellKey(id: "reload", name: "Reload", defaultKeystroke: nil, keystroke: nil)
    private static let newKey = ShellKey(
        id: "new-window",
        name: "New Window",
        defaultKeystroke: Keystroke(code: "KeyN", meta: true),
        keystroke: Keystroke(code: "KeyN", meta: true)
    )

    private static func mod(_ id: String) -> Value {
        .object(["id": .string(id), "name": .string(id.capitalized)])
    }

    private static func key(_ mod: String, _ command: String, issues: [Value]) -> Value {
        .object([
            "mod": Self.mod(mod),
            "command": .string(command),
            "title": .string(command.capitalized),
            "scope": .string("global"),
            "keystroke": KeyboardKeys.value(Keystroke(code: "KeyN", meta: true)),
            "issues": .array(issues)
        ])
    }

    private static func listed(_ keys: [Value]) -> Value {
        .object(["keys": .array(keys), "refused": .array([])])
    }
}
