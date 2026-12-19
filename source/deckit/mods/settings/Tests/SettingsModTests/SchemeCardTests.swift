//
//  SchemeCardTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/19/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct SchemeCardTests {
    // MARK: - Public
    @Test("a scheme's card lists its mods in turn with their patterns, then what opens it outside the app")
    func card() {
        let cards = SchemeCard.cards(Self.listed([
            Self.scheme("https", system: "browser", mods: [
                Self.entry("browser", "Browser", ["https:*", "https://example.com/*"]),
                Self.entry("everything", "Everything", ["*"])
            ])
        ]))
        let card = cards.first
        #expect(card?.name == "https:")
        let labels = ["Automatic: Browser", "Browser first", "Everything first", "Outside the app"]
        #expect(card?.choices.map(\.label) == labels)
        #expect(card?.chosen == SchemeCard.automatic)
        #expect(card?.rows.map(\.position) == ["1", "2"])
        #expect(card?.rows.map(\.trailing) == ["https:, https://example.com/*", "every address"])
        #expect(card?.defaultRow.label == "Opens in the system browser")
        #expect(card?.defaultRow.isMuted == true)
    }

    @Test("a scheme chosen to open outside the app offers it to no mod, and its own answer comes first")
    func outside() {
        let cards = SchemeCard.cards(Self.listed([
            Self.scheme("file", system: "file", chosen: ["system": .bool(true)], mods: [
                Self.entry("finder", "Finder", ["file:*"])
            ]),
            Self.scheme("*", mods: [])
        ]))
        #expect(cards.first?.chosen == SchemeCard.system)
        #expect(cards.first?.rows.map(\.position) == [HandlerRow.noPosition])
        #expect(cards.first?.rows.map(\.isMuted) == [true])
        #expect(cards.first?.defaultRow.position == "1")
        #expect(cards.last?.name == "Every other scheme")
        #expect(cards.last?.choices.map(\.label) == ["Automatic"])
        #expect(cards.last?.defaultRow.label == "Nothing opens it")
    }

    @Test("a mod chosen first is the menu's value, and each value is the choice the URLs mod takes")
    func choice() {
        let cards = SchemeCard.cards(Self.listed([
            Self.scheme("http", chosen: ["mod": .string("everything")], mods: [
                Self.entry("browser", "Browser", ["http:*"]),
                Self.entry("everything", "Everything", ["*"])
            ])
        ]))
        #expect(cards.first?.chosen == "everything")
        #expect(cards.first?.choices.first?.label == "Automatic")
        #expect(SchemeCard.choice(SchemeCard.automatic) == .null)
        #expect(SchemeCard.choice(SchemeCard.system) == .object(["system": .bool(true)]))
        #expect(SchemeCard.choice("browser") == .object(["mod": .string("browser")]))
        #expect(SchemeCard.cards(nil).isEmpty)
    }

    // MARK: - Private
    private static func listed(_ schemes: [Value]) -> Value {
        .object(["schemes": .array(schemes), "refused": .array([])])
    }

    private static func scheme(
        _ scheme: String,
        system: String? = nil,
        chosen: [String: Value]? = nil,
        mods: [Value]
    ) -> Value {
        .object([
            "scheme": .string(scheme),
            "system": system.map(Value.string) ?? .null,
            "chosen": chosen.map(Value.object) ?? .null,
            "mods": .array(mods)
        ])
    }

    private static func entry(_ id: String, _ name: String, _ patterns: [String]) -> Value {
        .object([
            "mod": .object(["id": .string(id), "name": .string(name)]),
            "patterns": .array(patterns.map(Value.string))
        ])
    }
}
