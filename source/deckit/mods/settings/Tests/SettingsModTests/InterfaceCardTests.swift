//
//  InterfaceCardTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/19/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct InterfaceCardTests {
    // MARK: - Public
    @Test("an interface's card names its owner, the first to provide it, and offers the providers that can be pinned")
    func card() {
        let cards = InterfaceCard.cards(.array([
            Self.queue("switcher/actions", name: "Switcher", owner: "switcher", providers: [
                Self.provider("switcher", "Switcher", majors: [1, 2]),
                Self.provider("other", "Other", pinnable: false),
                Self.provider("gone", nil)
            ])
        ]))
        let card = cards.first
        #expect(card?.description == "Defined by Switcher.")
        #expect(card?.choices.map(\.label) == ["Automatic: Switcher", "Pinned: Switcher", "Pinned: gone (not found)"])
        #expect(card?.chosen == InterfaceCard.automatic)
        #expect(card?.rows.map(\.label) == ["Switcher", "Other", "gone (not found)"])
        #expect(card?.rows.map(\.isOwner) == [true, false, false])
        #expect(card?.rows.map(\.isMuted) == [false, true, true])
        #expect(card?.rows.first?.trailing == "v1, v2")
    }

    @Test("a pinned owner is the menu's value, offered while it holds the pin, and an interface none provides says so")
    func pinned() {
        let cards = InterfaceCard.cards(.array([
            Self.queue("a/b", name: nil, owner: "other", pinned: true, providers: [
                Self.provider("first", "First"),
                Self.provider("other", "Other", pinnable: false)
            ]),
            Self.queue("c/d", name: nil, owner: nil, providers: [])
        ]))
        #expect(cards.first?.chosen == "other")
        #expect(cards.first?.choices.map(\.label) == ["Automatic: First", "Pinned: First", "Pinned: Other"])
        #expect(cards.first?.description == "No mod found defines it.")
        #expect(cards.last?.rows.isEmpty == true)
        #expect(cards.last?.choices.map(\.label) == ["Automatic"])
        #expect(InterfaceCard.cards(nil).isEmpty)
    }

    // MARK: - Private
    private static func queue(
        _ interface: String,
        name: String?,
        owner: String?,
        pinned: Bool = false,
        providers: [Value]
    ) -> Value {
        .object([
            "interface": .string(interface),
            "name": name.map(Value.string) ?? .null,
            "owner": owner.map(Value.string) ?? .null,
            "pinned": .bool(pinned),
            "providers": .array(providers)
        ])
    }

    private static func provider(
        _ id: String,
        _ name: String?,
        majors: [Double] = [1],
        pinnable: Bool = true
    ) -> Value {
        .object([
            "id": .string(id),
            "name": name.map(Value.string) ?? .null,
            "majors": .array(majors.map(Value.number)),
            "pinnable": .bool(pinnable)
        ])
    }
}
