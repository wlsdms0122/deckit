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
    @Test("a row reads its mod's name and version from its manifest, a mod with none shown so, in the list's order")
    func rows() {
        let rows = ModRow.rows(.array([
            Self.entry("editor", manifest: ["name": .string("Editor"), "version": .string("1.0.0")]),
            .object(["mod": .object(["name": .string("No Id")])]),
            Self.entry("bare", manifest: [:])
        ]))
        #expect(rows.map(\.name) == ["Editor", "bare"])
        #expect(rows.map(\.version) == ["1.0.0", ModRow.noVersion])
        #expect(ModRow.rows(nil).isEmpty)
    }

    @Test("a mod not running says what its run is doing, one refused or whose run failed says why as its failure")
    func notes() {
        let list = Value.array(["a", "b", "c", "d", "e"].map { id in Self.entry(id, manifest: [:]) } + [
            .object(["id": .string("f"), "refusal": .object(["message": .string("bad manifest")])])
        ])
        let runs = Value.array([
            Self.run("a", ["state": .string("launching")]),
            Self.run("b", ["state": .string("notRunning")]),
            Self.run("c", ["state": .string("notRunning"), "problem": .string("did not start")]),
            Self.run("d", ["state": .string("running"), "problem": .string("uses a gone interface")]),
            Self.run("e", ["state": .string("running")])
        ])
        let rows = ModRow.rows(list, runs: runs)
        #expect(rows.map(\.note) == ["starting", "stopped", "", "", "", ""])
        #expect(rows.map(\.failure) == ["", "", "did not start", "uses a gone interface", "", "bad manifest"])
        #expect(rows.map(\.isRunning) == [true, true, true, true, true, false])
    }

    // MARK: - Private
    private static func entry(_ id: String, manifest: [String: Value]) -> Value {
        .object(["id": .string(id), "mod": .object(manifest)])
    }

    private static func run(_ id: String, _ members: [String: Value]) -> Value {
        .object(members.merging(["id": .string(id)]) { _, new in new })
    }
}
