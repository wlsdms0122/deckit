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

    @Test("Escape on the row shown gives the switch up: none opens, and the release after it ends none")
    func escapeOnRow() {
        let apps = SwitcherApps()
        _ = apps.begin(["a", "b", "c"], back: false)
        #expect(apps.held())
        #expect(apps.cancel() == SwitcherSwitchEnd(open: nil, wasShown: true))
        #expect(apps.release() == nil)
    }

    @Test("the row is as wide as its apps, nine at most, with the same room on its left as on its right")
    func rowWidth() {
        let one = SwitcherRowView.cell + SwitcherRowView.spacing
        #expect(SwitcherRowView.width(1) == SwitcherRowView.cell + SwitcherRowView.inset * 2)
        #expect(SwitcherRowView.width(3) == SwitcherRowView.width(1) + one * 2)
        #expect(SwitcherRowView.width(12) == SwitcherRowView.width(9))
        #expect(SwitcherRowView.width(9) == SwitcherRowView.width(1) + one * 8)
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

    @Test("what a mod answers for a query comes above what it matches, and its fallbacks below")
    func answered() {
        let found = SwitcherAction.given(.object(["label": .string("Probe")]), of: "m")
        let fallback = SwitcherAction.given(
            .object(["label": .string("Ask"), "fallback": .bool(true)]),
            of: "m"
        )
        let items = SwitcherList.items(
            apps: Self.apps,
            recent: [],
            actions: [],
            searched: [fallback, found].compactMap { $0 },
            query: "date"
        )
        #expect(items.map(\.label) == ["Probe", "Calendar", "Ask"])
        #expect(Set(items.map(\.id)).count == items.count)
    }

    @Test("typed, the first app matched is picked over an answer above it; with no app matched, the first row")
    func pickedFirst() {
        let found = SwitcherAction.given(.object(["label": .string("Probe")]), of: "m")
        let answered = SwitcherList.items(
            apps: Self.apps,
            recent: [],
            actions: [],
            searched: [found].compactMap { $0 },
            query: "date"
        )
        let calendar = answered.first { $0.label == "Calendar" }?.id
        #expect(SwitcherList.picked(answered, query: "date") == calendar)
        let none = SwitcherList.items(
            apps: Self.apps,
            recent: [],
            actions: [],
            searched: [found].compactMap { $0 },
            query: "zzz"
        )
        #expect(SwitcherList.picked(none, query: "zzz") == none.first?.id)
        #expect(none.first?.label == "Probe")
    }

    @Test("an app named as typed ranks over one that has it as a keyword, picked before it")
    func nameOverKeyword() {
        let apps = [
            ShellApp(id: "s", name: "Settings", icon: "", keywords: ["mods"], open: true, attention: false),
            ShellApp(id: "m", name: "Mods", icon: "", keywords: [], open: true, attention: false)
        ]
        let items = SwitcherList.items(apps: apps, recent: ["s", "m"], actions: [], query: "mods")
        #expect(items.map(\.label) == ["Mods", "Settings"])
        #expect(SwitcherList.picked(items, query: "mods") == items.first?.id)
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

    @Test("a mod's actions with no group come first, then each group under its heading, as each first comes")
    func groups() {
        let given = [("One", ""), ("Two", "Later"), ("Three", ""), ("Four", "Soon"), ("Five", "Later")]
        let actions = given.compactMap { label, group in
            SwitcherAction.given(.object(["label": .string(label), "group": .string(group)]), of: "c")
        }
        let items = SwitcherList.items(apps: [], recent: [], actions: actions, query: "")
        #expect(items.map(\.label) == ["c", "One", "Three", "Later", "Two", "Five", "Soon", "Four"])
        #expect(items.filter { $0.kind == .heading }.map(\.id) == ["heading:c", "heading:c:Later", "heading:c:Soon"])
        let found = SwitcherList.items(apps: [], recent: [], actions: actions, query: "five")
        #expect(found.map(\.label) == ["Five"])
    }

    @Test("an action's tone is one of the scale's, info where it names none or another")
    func tones() {
        let tone = { (given: Value?) in
            SwitcherAction.given(.object(["label": .string("Go"), "tone": given ?? .null]), of: "m")?.tone
        }
        #expect(tone(.string("alert")) == .alert)
        #expect(tone(.string("warn")) == .warn)
        #expect(tone(.string("loud")) == .info)
        #expect(tone(nil) == .info)
    }

    @Test("⌘ with a number picks that row of the first nine, headings not counted; past them it picks none")
    @MainActor
    func numbers() {
        let board = SwitcherBoard()
        var picked: [String] = []
        board.onPick = { picked.append($0.label) }
        let actions = (1...10).compactMap { SwitcherAction.given(.object(["label": .string("A\($0)")]), of: "m") }
        board.items = SwitcherList.items(apps: Self.apps, recent: [], actions: actions, query: "")
        #expect(SwitcherList.numbered(board.items).count == 9)
        #expect(board.takeNumber(1))
        #expect(board.takeNumber(4))
        #expect(board.takeNumber(9))
        #expect(!board.takeNumber(10))
        #expect(!board.takeNumber(nil))
        #expect(picked == ["Alpha", "A1", "A6"])
    }

    @Test("a query is asked once for each text set, the same text set again asking nothing")
    @MainActor
    func queryAskedOnce() {
        let board = SwitcherBoard()
        var asked: [String] = []
        board.onQuery = { asked.append($0) }
        board.text = "pro"
        board.text = "pro"
        board.text = "probe"
        board.items = []
        board.text = "probe"
        #expect(asked == ["pro", "probe"])
    }
}
