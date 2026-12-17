//
//  ModsSearchTests.swift
//  ModsModTests
//
//  Created by JSilver on 12/17/26.
//

import Testing
import DeckitKit
@testable import ModsMod

// The Mods mod's search as the web mod's is checked (test/all-mods.js).
@Suite("Mods search")
struct ModsSearchTests {
    // MARK: - Property
    private static let mods = [
        Self.mod("editor", "Editor", ["code", "text"]),
        Self.mod("note", "Note", ["memo", "text"]),
        Self.mod("settings", "Settings", ["설정", "preferences"]),
        Self.mod("texts", "Texts", [])
    ]

    // MARK: - Public
    @Test("nothing typed lists every mod, as listed")
    func nothingTyped() {
        #expect(Self.ids("  ") == ["editor", "note", "settings", "texts"])
    }

    @Test("a mod is found by its name")
    func byName() {
        #expect(Self.ids("set") == ["settings"])
    }

    @Test("a mod is found by a keyword")
    func byKeyword() {
        #expect(Self.ids("설정") == ["settings"])
    }

    @Test("a name found ranks before a keyword found")
    func nameFirst() {
        let found = Self.ids("text")
        #expect(found.first == "texts")
        #expect(found.count == 3)
    }

    @Test("what matches nothing finds nothing")
    func none() {
        #expect(Self.ids("zzz").isEmpty)
    }

    // MARK: - Private
    private static func ids(_ query: String) -> [String] {
        ModsSearch.search(mods, query).map(\.id)
    }

    private static func mod(_ id: String, _ name: String, _ keywords: [String]) -> ShellApp {
        ShellApp(id: id, name: name, icon: "", keywords: keywords, open: false, attention: false)
    }
}
