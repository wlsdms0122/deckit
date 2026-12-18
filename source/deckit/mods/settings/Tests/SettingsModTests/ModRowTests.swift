//
//  ModRowTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct ModRowTests {
    // MARK: - Public
    @Test("a row reads its mod's name and version, a mod with none shown so, in the list's order")
    func rows() {
        let rows = ModRow.rows(.array([
            Self.mod(["id": .string("editor"), "name": .string("Editor"), "version": .string("1.0.0")]),
            .object(["name": .string("No Id")]),
            Self.mod(["id": .string("bare")])
        ]))
        #expect(rows.map(\.name) == ["Editor", "bare"])
        #expect(rows.map(\.version) == ["1.0.0", ModRow.noVersion])
        #expect(ModRow.rows(nil).isEmpty)
    }

    @Test("a mod not running says what it is doing, one that failed to load says why as its failure")
    func notes() {
        let rows = ModRow.rows(.array([
            Self.mod(["id": .string("a"), "state": .string("launching")]),
            Self.mod(["id": .string("b"), "notLoaded": .string("turned off")]),
            Self.mod(["id": .string("c"), "notLoaded": .string("bad manifest"), "failed": .bool(true)]),
            Self.mod(["id": .string("d"), "state": .string("running"), "problem": .string("uses a gone interface")])
        ]))
        #expect(rows.map(\.note) == ["starting", "turned off", "", ""])
        #expect(rows.map(\.failure) == ["", "", "bad manifest", "uses a gone interface"])
        #expect(rows.map(\.isRunning) == [true, false, false, true])
    }

    // MARK: - Private
    private static func mod(_ members: [String: Value]) -> Value {
        .object(members)
    }
}
