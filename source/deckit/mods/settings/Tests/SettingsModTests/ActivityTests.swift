//
//  ActivityTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Testing
import DeckitKit
@testable import SettingsMod

struct ActivityTests {
    // MARK: - Public
    @Test("the running mods are listed in the list's order, a background one said so, a stopped one left out")
    func runs() {
        let list = Value.array([
            Self.entry("switcher", "Switcher", background: "Keeps the windows"),
            Self.entry("editor", "Editor"),
            Self.entry("gone", "Gone")
        ])
        let runs = Value.array([
            Self.run("editor", "launching"),
            Self.run("switcher", "running", launchedAt: 1_000_000),
            Self.run("gone", "notRunning")
        ])
        let interfaces = Value.array([
            .object(["interface": .string("switcher/actions"), "owner": .string("switcher")])
        ])
        let rows = ActivityRun.runs(list, runs: runs, interfaces: interfaces)
        #expect(rows.map(\.name) == ["Switcher", "Editor"])
        #expect(rows.map(\.stateText) == ["", "Starting"])
        #expect(rows.map(\.ownsInterface) == [true, false])
        #expect(rows.map(\.canRestart) == [true, false])
        #expect(rows.first?.line(at: Date(timeIntervalSince1970: 1000 + 125 * 60)) == "In the background, 2 h 5 min")
        #expect(rows.last?.line(at: Date()) == "")
    }

    @Test("what is wrong with a run is its problem, its refusal at launch and what was last refused here")
    func problems() {
        let runs = Value.array([
            .object([
                "id": .string("a"),
                "state": .string("terminating"),
                "problem": .string("It crashed"),
                "refusal": .object(["message": .string("No permission")])
            ])
        ])
        let rows = ActivityRun.runs(.array([Self.entry("a", "A")]), runs: runs, refusals: ["a": "Not now"])
        #expect(rows.first?.problems == ["It crashed", "No permission", "Not now"])
        #expect(rows.first?.canQuit == false)
    }

    @Test("a time run is said in the largest unit that fits")
    func elapsed() {
        #expect(ActivityRun.elapsedText(30) == "less than a minute")
        #expect(ActivityRun.elapsedText(5 * 60) == "5 min")
        #expect(ActivityRun.elapsedText((3 * 24 + 2) * 3600) == "3 d 2 h")
    }

    @Test("the background mods are those whose manifest gives a reason, with it")
    func backgrounds() {
        let list = Value.array([Self.entry("n", "Notifications", background: "Takes them"), Self.entry("e", "Editor")])
        #expect(
            ActivityBackground.backgrounds(list) == [
                ActivityBackground(id: "n", name: "Notifications", reason: "Takes them")
            ]
        )
    }

    // MARK: - Private
    private static func entry(_ id: String, _ name: String, background: String? = nil) -> Value {
        var mod: [String: Value] = ["name": .string(name)]
        if let background { mod["background"] = .string(background) }
        return .object(["id": .string(id), "mod": .object(mod)])
    }

    private static func run(_ id: String, _ state: String, launchedAt: Double? = nil) -> Value {
        .object([
            "id": .string(id),
            "state": .string(state),
            "launchedAt": launchedAt.map(Value.number) ?? .null
        ])
    }
}
