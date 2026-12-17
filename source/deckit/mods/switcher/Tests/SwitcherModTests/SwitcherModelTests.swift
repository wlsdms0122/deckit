//
//  SwitcherModelTests.swift
//  SwitcherModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SwitcherMod

@Suite("Switcher model")
struct SwitcherModelTests {
    // MARK: - Property
    private static let apps = [
        ShellApp(id: "a", name: "Alpha", icon: "", keywords: ["first"], open: true, attention: false),
        ShellApp(id: "b", name: "Beta", icon: "", keywords: [], open: false, attention: false),
        ShellApp(id: "c", name: "Calendar", icon: "", keywords: ["date"], open: true, attention: false)
    ]

    // MARK: - Public
    @Test("no app open begins no switch")
    func noApps() {
        let apps = SwitcherApps()
        #expect(!apps.begin([], back: false))
        #expect(apps.state == nil)
    }

    @Test("the first press picks the app after the one in front, and a press past the last comes round")
    func pressesGoRound() {
        let apps = SwitcherApps()
        #expect(apps.begin(["a", "b", "c"], back: false))
        #expect(apps.state?.at == 1)
        apps.step(back: false)
        apps.step(back: false)
        #expect(apps.state?.at == 0)
        apps.step(back: true)
        #expect(apps.state?.at == 2)
        #expect(!apps.begin(["x", "y"], back: false))
    }

    @Test("the first press with Shift picks the last app, and held, the row comes once")
    func backAndHeld() {
        let apps = SwitcherApps()
        _ = apps.begin(["a", "b", "c"], back: true)
        #expect(apps.state?.at == 2)
        #expect(apps.held())
        #expect(!apps.held())
        apps.point(0)
        #expect(apps.release() == SwitcherSwitchEnd(open: "a", wasShown: true))
        #expect(apps.state == nil)
    }

    @Test("an app chosen in the row opens, given up none opens, and with no switch a release ends none")
    func chooseAndCancel() {
        let apps = SwitcherApps()
        _ = apps.begin(["a", "b"], back: false)
        #expect(apps.choose(0) == SwitcherSwitchEnd(open: "a", wasShown: false))
        _ = apps.begin(["a", "b"], back: false)
        #expect(apps.cancel() == SwitcherSwitchEnd(open: nil, wasShown: false))
        #expect(apps.release() == nil)
    }

    @Test("with no query the apps come those last in front first, then each mod's actions under its name")
    func listed() {
        let action = SwitcherAction.given(.object(["label": .string("New Event")]), of: "c")
        let items = SwitcherList.items(
            apps: Self.apps,
            recent: ["c", "a"],
            actions: [action].compactMap { $0 },
            query: ""
        )
        #expect(items.map(\.label) == ["Apps", "Calendar", "Alpha", "Beta", "Calendar", "New Event"])
        #expect(items.map(\.kind) == [.heading, .app, .app, .app, .heading, .action])
    }

    @Test("a query lists what it matches, by name or keyword, best first and with no headings")
    func searched() {
        let items = SwitcherList.items(apps: Self.apps, recent: [], actions: [], query: "date")
        #expect(items.map(\.label) == ["Calendar"])
        let named = SwitcherList.items(apps: Self.apps, recent: [], actions: [], query: "alp")
        #expect(named.first?.label == "Alpha")
    }

    @Test("an action with no label is none; a declared one keeps its command and args")
    func actionsRead() {
        #expect(SwitcherAction.given(.object(["hint": .string("x")]), of: "m") == nil)
        let declared = SwitcherAction.declared(
            .object(["label": .string("Go"), "command": .string("go")]),
            of: "m"
        )
        #expect(declared?.command == "go")
        #expect(declared?.args == .object([:]))
        #expect(declared?.value == .null)
    }
}
