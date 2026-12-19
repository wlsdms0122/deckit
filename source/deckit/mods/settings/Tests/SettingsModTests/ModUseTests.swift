//
//  ModUseTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct ModUseTests {
    // MARK: - Property
    private let interfaces = Value.array([
        .object([
            "interface": .string("deckit/notes"),
            "owner": .string("note"),
            "providers": .array([.object(["id": .string("note"), "name": .string("Note")])]),
            "clients": .array([.object(["id": .string("editor"), "major": .number(2)])])
        ]),
        .object([
            "interface": .string("deckit/frames"),
            "providers": .array([]),
            "clients": .array([
                .object(["id": .string("editor"), "major": .number(1), "problem": .string("v1 is gone")]),
                .object(["id": .string("bot"), "major": .number(1)])
            ])
        ])
    ])

    // MARK: - Public
    @Test("a mod's interfaces are each it uses, with its owner's name, and one that reaches no one says why")
    func uses() {
        let uses = ModUse.uses(of: "editor", in: interfaces)
        #expect(uses.map(\.text) == ["deckit/notes v2 · Note", "deckit/frames v1"])
        #expect(uses.map(\.isQuiet) == [false, true])
        #expect(uses.map(\.why) == ["", "v1 is gone"])
        #expect(ModUse.uses(of: "bot", in: interfaces).map(\.why) == ["No other mod owns deckit/frames"])
        #expect(ModUse.uses(of: "note", in: interfaces).isEmpty)
    }

    @Test("a child's view is said shown in its parent's owner, by name where one owns it")
    func view() {
        let manifest = Value.object(["fields": .object(["view": .object(["parent": .string("deckit/notes")])])])
        let uses = ModUse.uses(of: "editor", in: interfaces)
        #expect(ModDetails(manifest: manifest, folder: nil, uses: uses).view == "Shown in Note")
        #expect(ModDetails(manifest: manifest, folder: nil).view == "Shown in the owner of deckit/notes")
        #expect(ModDetails(manifest: .object([:]), folder: nil).view.isEmpty)
    }
}
