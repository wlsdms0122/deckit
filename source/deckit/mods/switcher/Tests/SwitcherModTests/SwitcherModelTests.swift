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

    @Test("with no query each mod's actions come under its name, the apps in the row over the list")
    func listed() {
        let action = SwitcherAction.given(.object(["label": .string("New Event")]), of: "c")
        let items = SwitcherList.items(apps: Self.apps, actions: [action].compactMap { $0 }, query: "")
        #expect(items.map(\.label) == ["Calendar", "New Event"])
        #expect(items.map(\.kind) == [.heading, .action])
        #expect(SwitcherList.order(Self.apps, by: ["c", "a"]).map(\.id) == ["c", "a", "b"])
    }

    @Test("the row shows five apps and the cell that turns it, which turns it to every app and back")
    func row() {
        let every = (1...7).map {
            ShellApp(id: "\($0)", name: "App \($0)", icon: "", keywords: [], open: false, attention: false)
        }
        var cells = SwitcherCells()
        cells.lay(every, query: "", isInside: false)
        #expect(cells.cells.map(\.key) == ["1", "2", "3", "4", "5", SwitcherCell.turnKey])
        #expect(cells.at == nil)
        let acrossList = cells.across(1)
        let up = cells.move(-1, isAtTop: true, listHasRow: true)
        let acrossRow = cells.across(1)
        #expect(!acrossList && up && acrossRow)
        #expect(cells.picked?.key == "2")
        let down = cells.move(1, isAtTop: false, listHasRow: true)
        #expect(down && cells.at == nil)
        cells.turn(every)
        #expect(cells.isGrid && cells.cells.count == every.count + 1)
        #expect(cells.picked?.isTurn == true)
        cells.turn(every)
        #expect(!cells.isGrid && cells.cells.count == SwitcherCells.columns)
        cells.lay(every, query: "", isInside: true)
        #expect(cells.cells.isEmpty)
    }

    @Test("typed, the apps that match come first in the row, ranked, the first picked; with none, the list's first")
    func searched() {
        var cells = SwitcherCells()
        cells.lay(Self.apps, query: "date", isInside: false)
        cells.pickFirst(query: "date")
        #expect(cells.cells.map(\.key) == ["c"])
        #expect(cells.at == 0)
        cells.lay(Self.apps, query: "alp", isInside: false)
        #expect(cells.picked?.key == "a")
        cells.lay(Self.apps, query: "zzz", isInside: false)
        cells.pickFirst(query: "zzz")
        #expect(cells.cells.isEmpty && cells.at == nil)
        #expect(SwitcherList.items(apps: Self.apps, actions: [], query: "date").isEmpty)
    }

    @Test("what a mod answers for a query comes above what it matches, and its fallbacks below")
    func answered() {
        let found = SwitcherAction.given(.object(["label": .string("Probe"), "value": .string("probe")]), of: "m")
        let fallback = SwitcherAction.given(
            .object(["label": .string("Ask"), "fallback": .bool(true)]),
            of: "m"
        )
        let items = SwitcherList.items(
            apps: Self.apps,
            actions: [],
            searched: [fallback, found].compactMap { $0 },
            query: "date"
        )
        #expect(items.map(\.label) == ["Probe", "Ask"])
        #expect(SwitcherList.picked(items) == items.first?.id)
        #expect(Set(items.map(\.id)).count == items.count)
    }

    @Test("an app named as typed ranks over one that has it as a keyword in the row")
    func nameOverKeyword() {
        let apps = [
            ShellApp(id: "s", name: "Settings", icon: "", keywords: ["mods"], open: true, attention: false),
            ShellApp(id: "m", name: "Mods", icon: "", keywords: [], open: true, attention: false)
        ]
        var cells = SwitcherCells()
        cells.lay(apps, query: "mods", isInside: false)
        #expect(cells.cells.map(\.key) == ["m", "s"])
    }

    @Test("Up from the list's first row picks a cell, Return on it opens its app, Escape turns the grid back")
    @MainActor
    func boardCells() {
        let board = SwitcherBoard()
        var opened: [String] = []
        board.onOpen = { opened.append($0.id) }
        let actions = [SwitcherAction.given(.object(["label": .string("Set"), "value": .number(1)]), of: "m")]
        board.items = [.apps] + SwitcherList.items(apps: [], actions: actions.compactMap { $0 }, query: "")
        board.active = SwitcherList.picked(board.items)
        let every = (1...7).map {
            ShellApp(id: "\($0)", name: "App \($0)", icon: "", keywords: [], open: true, attention: false)
        }
        board.apps = every
        board.cells.lay(every, query: "", isInside: false)
        #expect(board.move(-1))
        #expect(board.active == nil)
        #expect(board.across(1))
        board.enter(nil)
        #expect(opened == ["2"])
        board.choose(SwitcherCell.turnKey)
        #expect(board.cells.isGrid)
        #expect(board.back())
        #expect(!board.cells.isGrid)
        #expect(!board.back())
        board.point(nil)
        #expect(!board.move(1))
    }

    @Test("a typed cell keeps the letters of its app's name matched; Backspace in an empty field turns the grid back")
    @MainActor
    func cellLetters() {
        var cells = SwitcherCells()
        cells.lay(Self.apps, query: "cal", isInside: false)
        #expect(cells.cells.map(\.key) == ["c"])
        #expect(cells.cells.first?.lit == [0, 1, 2])
        let board = SwitcherBoard()
        board.apps = Self.apps
        board.cells.lay(Self.apps, query: "", isInside: false)
        #expect(!board.erase())
        board.cells.turn(Self.apps)
        board.text = "x"
        #expect(!board.erase())
        board.text = ""
        #expect(board.erase())
        #expect(!board.cells.isGrid)
    }

    @Test("an open app's cell picked has a Quit menu, which quits its app; a closed app's has none")
    @MainActor
    func cellQuit() {
        let board = SwitcherBoard()
        var quit: [String] = []
        board.onQuit = { quit.append($0.app?.id ?? "") }
        board.cells.lay(Self.apps, query: "", isInside: false)
        #expect(!board.quitMenu())
        board.point("b")
        #expect(!board.quitMenu())
        board.point("a")
        #expect(board.quitMenu())
        #expect(board.quitting == "a")
        board.quit("a")
        #expect(board.quitting == nil)
        #expect(quit == ["a"])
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
        let items = SwitcherList.items(apps: [], actions: actions, query: "")
        #expect(items.map(\.label) == ["c", "One", "Three", "Later", "Two", "Five", "Soon", "Four"])
        #expect(items.filter { $0.kind == .heading }.map(\.id) == ["heading:c", "heading:c:Later", "heading:c:Soon"])
        let found = SwitcherList.items(apps: [], actions: actions, query: "five")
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
        let actions = (1...10).compactMap {
            SwitcherAction.given(.object(["label": .string("A\($0)"), "value": .number(Double($0))]), of: "m")
        }
        board.items = SwitcherList.items(apps: Self.apps, actions: actions, query: "")
        #expect(SwitcherList.numbered(board.items).count == 9)
        #expect(board.takeNumber(1))
        #expect(board.takeNumber(4))
        #expect(board.takeNumber(9))
        #expect(!board.takeNumber(10))
        #expect(!board.takeNumber(nil))
        #expect(picked == ["A1", "A4", "A9"])
    }

    @Test("while the rows wait for their answer, Return and a number are held and run on the answer, by its rows")
    @MainActor
    func heldForAnswer() {
        let board = SwitcherBoard()
        var picked: [String] = []
        var held: [SwitcherHeld] = []
        board.onPick = { picked.append($0.label) }
        board.onHold = { held.append($0) }
        let rows = { (labels: [String]) in
            labels.compactMap { SwitcherAction.given(.object(["label": .string($0), "value": .string($0)]), of: "m") }
        }
        board.items = SwitcherList.items(apps: [], actions: rows(["Old"]), query: "")
        board.active = board.items.first(where: \.isActionable)?.id
        board.isProvisional = true

        #expect(board.takeNumber(2), "a number is taken while held")
        board.enter(board.items.first(where: \.isActionable))
        #expect(picked.isEmpty, "nothing runs before the answer")
        #expect(held.map(\.number) == [2, nil])
        #expect(held.map(\.aimed) == [nil, nil], "the pick was not moved")

        board.items = SwitcherList.items(apps: [], actions: rows(["New", "Next"]), query: "")
        board.active = board.items.first(where: \.isActionable)?.id
        board.isProvisional = false
        board.release(held[0])
        board.release(held[1])
        board.release(SwitcherHeld(query: "", number: nil, aimed: "gone"))
        #expect(picked == ["Next", "New"], "a number by place, Return the answer's pick, an aimed row gone none")
    }

    @Test("with no query the Now actions come first under their heading, a round at a time across mods")
    @MainActor
    func nowFirst() async {
        let given = SwitcherGiven()
        let now = { (labels: [String]) in
            Value.object([
                "now": .function(Function { _ in
                    .array(labels.map { .object(["label": .string($0), "value": .string($0)]) })
                })
            ])
        }
        given.set(now(["M1", "M2", "M3"]), of: "m")
        given.set(now(["N1"]), of: "n")
        let landing = given.now()
        await landing.settle(within: .seconds(5))
        let actions = landing.actions
        #expect(actions.map(\.label) == ["M1", "N1", "M2"])
        let items = SwitcherList.items(apps: Self.apps, actions: [], now: actions, query: "")
        #expect(items.prefix(4).map(\.label) == ["Now", "M1", "N1", "M2"])
        #expect(items[1].place == .now)
        #expect(SwitcherList.picked(items) == items[1].id)
        #expect(SwitcherList.items(apps: [], actions: [], now: actions, query: "m").isEmpty)
    }

    @Test("a mod's list is what it lists under it, its Now actions apart")
    @MainActor
    func listApart() async {
        let given = SwitcherGiven()
        let source = Value.object([
            "list": .function(Function { _ in .array([.object(["label": .string("Listed"), "value": .null])]) }),
            "now": .function(Function { _ in .array([.object(["label": .string("Now"), "value": .bool(true)])]) })
        ])
        given.set(source, of: "m")
        #expect(await given.actions().map(\.label) == ["Listed"])
        let landing = given.now()
        await landing.settle(within: .seconds(5))
        #expect(landing.actions.map(\.label) == ["Now"])
    }

    @Test("the Now strip waits a moment for a slow mod, then takes its actions as they land")
    @MainActor
    func nowWaits() async {
        let given = SwitcherGiven()
        let now = { (label: String, delay: Duration) in
            Value.object([
                "now": .function(Function { _ in
                    try await Task.sleep(for: delay)
                    return .array([.object(["label": .string(label), "value": .string(label)])])
                })
            ])
        }
        given.set(now("Fast", .zero), of: "a")
        given.set(now("Slow", .milliseconds(500)), of: "b")
        let landing = given.now()
        await landing.settle(within: .milliseconds(100))
        #expect(landing.actions.map(\.label) == ["Fast"])
        #expect(!landing.isLanded)
        await withCheckedContinuation { landed in
            landing.onLanded = { landed.resume() }
        }
        #expect(landing.actions.map(\.label) == ["Fast", "Slow"])
    }

    @Test("a tone colours the glyph, only alert washes a Now row, and each breathes in its own colour")
    func toneLooks() {
        let look = DeckitToken.dark
        #expect(SwitcherTone.info.glyph(in: look) == nil)
        #expect(SwitcherTone.warn.glyph(in: look) == look.warnInk)
        #expect(SwitcherTone.alert.glyph(in: look) == look.alertInk)
        #expect(SwitcherTone.ok.wash(in: look) == nil)
        #expect(SwitcherTone.alert.wash(in: look)?.opacity == look.alert.opacity * 0.1)
        #expect(SwitcherTone.info.peak(in: look) == look.selected)
        #expect(SwitcherTone.alert.peak(in: look).red == look.alert.red)
        #expect(SwitcherBreath.turns.map(\.strength) == [1, 0, 0.65, 0, 0.35, 0])
    }

    @Test("an action reads its icon, attention and opens; one with nothing to run is never picked")
    func actionsAsTheWeb() {
        let action = { (fields: [String: Value]) in
            SwitcherAction.given(.object(fields.merging(["label": .string("Go")]) { given, _ in given }), of: "m")
        }
        let opening = action([
            "icon": .string("star"),
            "attention": .bool(true),
            "value": .string("v"),
            "opens": .bool(true)
        ])
        #expect(opening?.icon == "star")
        #expect(opening?.attention == true)
        #expect(opening?.opens == true)
        #expect(action(["opens": .bool(true)])?.opens == false)
        let readOnly = action([:])
        #expect(readOnly?.isRunnable == false)
        let declared = SwitcherAction.declared(.object(["label": .string("Go"), "opens": .bool(true)]), of: "m")
        #expect(declared?.opens == false)
        let items = SwitcherList.items(apps: [], actions: [readOnly, opening].compactMap { $0 }, query: "")
        let rows = items.filter { $0.kind == .action }
        #expect(!SwitcherList.pickable(rows[0], running: []))
        #expect(SwitcherList.pickable(rows[1], running: []))
        #expect(SwitcherList.picked(items) == rows[1].id)
        #expect(SwitcherList.numbered(items) == [rows[1].id])
    }

    @Test("an action whose run is under way is not picked again; inside one opened, only its mod's answers")
    @MainActor
    func runningAndInside() async throws {
        let go = try #require(SwitcherAction.given(.object(["label": .string("Go"), "value": .number(1)]), of: "m"))
        let item = SwitcherItem.action(go, at: 0)
        #expect(!SwitcherList.pickable(item, running: [go]))
        #expect(SwitcherList.pickable(item, running: []))
        let given = SwitcherGiven()
        let search = { (answer: String) in
            Value.object([
                "search": .function(Function { args in
                    .array([.object(["label": .string("\(answer) \(args.last?.string ?? "")"), "value": .number(1)])])
                })
            ])
        }
        given.set(search("M"), of: "m")
        given.set(search("N"), of: "n")
        let opened = try #require(
            SwitcherAction.given(
                .object(["label": .string("Pick"), "value": .string("inner"), "opens": .bool(true)]),
                of: "m"
            )
        )
        let answered = await given.searched("x", within: opened)
        #expect(answered.map(\.label) == ["M inner"])
        let items = SwitcherList.items(
            apps: Self.apps,
            actions: [go],
            searched: answered,
            inside: opened,
            query: "x"
        )
        #expect(items.map(\.label) == ["M inner"])
        #expect(items.first?.place == .inside)
    }

    @Test("the chip over a list an action opened names it after its icon, a Now row's after its mod's app icon")
    func scopeChip() throws {
        let plain = try #require(
            SwitcherAction.given(.object(["label": .string("Pick"), "opens": .bool(true)]), of: "m")
        )
        let glyphed = try #require(
            SwitcherAction.given(
                .object(["label": .string("Find"), "icon": .string("search"), "opens": .bool(true)]),
                of: "m"
            )
        )
        let now = SwitcherItem.action(plain, at: 0, place: .now)
        #expect(SwitcherItem.action(plain, at: 0).scope(modIcon: "app") == QuickPickScope("Pick"))
        #expect(now.scope(modIcon: "app") == QuickPickScope("Pick", icon: "app"))
        #expect(now.scope(modIcon: "") == QuickPickScope("Pick"))
        let found = SwitcherItem.action(glyphed, at: 0, place: .now).scope(modIcon: "app")
        #expect(found == QuickPickScope("Find", icon: "search", isAppIcon: false))
    }

    @Test("a run's row shows it running, then done or failed, with what it said under the list until typing")
    @MainActor
    func runMarks() async throws {
        let go = try #require(SwitcherAction.given(.object(["label": .string("Go"), "value": .number(1)]), of: "m"))
        let stop = try #require(SwitcherAction.given(.object(["label": .string("Stop"), "value": .number(2)]), of: "m"))
        var marks = SwitcherMarks()
        let items = [SwitcherItem.action(go, at: 0), SwitcherItem.action(stop, at: 1)]
        #expect(marks.message(under: items).isEmpty)
        #expect(marks.message(under: [.heading("Apps")]) == SwitcherMarks.noMatch)
        marks.mark(go, .running)
        marks.mark(stop, .running)
        #expect(marks.running == [go, stop])
        #expect(!SwitcherList.pickable(items[0], running: marks.running))
        marks.end(go, saying: SwitcherSaid(text: "Copied", isAlert: false))
        marks.end(stop, saying: SwitcherSaid(text: "No disk", isAlert: true))
        #expect(marks.status(of: go) == .done)
        #expect(marks.status(of: stop) == .failed)
        #expect(marks.message(under: items) == "No disk")
        #expect(marks.said?.isAlert == true)
        marks.mark(go, .running)
        marks.forgetSettled()
        #expect(marks.said == nil)
        #expect(marks.status(of: go) == .running)
        #expect(marks.status(of: stop) == nil)
        let given = SwitcherGiven()
        given.set(.object(["run": .function(Function { _ in .string("Copied") })]), of: "m")
        #expect(try await given.run(go) == .string("Copied"))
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

    @Test("with nothing typed, the listed actions used most come under Recent after Now, the action glyph leading")
    func recentBlock() {
        let actions = ["One", "Two", "Three"].compactMap { label in
            SwitcherAction.given(.object(["label": .string(label), "value": .string(label)]), of: "c")
        }
        let used = [
            SwitcherUses.key(of: actions[2]): 8.0,
            SwitcherUses.key(of: actions[0]): 2.0
        ]
        let items = SwitcherList.items(apps: [], actions: actions, used: used, query: "")
        #expect(items.map(\.label) == ["Recent", "Three", "One", "c", "One", "Two", "Three"])
        #expect(items[1].place == .recent)
        #expect(SwitcherList.numbered(items).count == 5)
        let found = SwitcherList.items(apps: [], actions: actions, used: used, query: "three")
        #expect(found.map(\.label) == ["Three"])
        let none = SwitcherList.items(apps: [], actions: actions, query: "")
        #expect(!none.contains { $0.label == "Recent" })
    }

    @Test("a use is kept by what the action runs, counted up, and outweighs an older one used as often")
    func usesKept() throws {
        let given: Value = .object(["label": .string("Go"), "value": .object(["b": .number(1), "a": .string("x")])])
        let action = try #require(SwitcherAction.given(given, of: "c"))
        let same = try #require(SwitcherAction.given(given, of: "c"))
        #expect(SwitcherUses.key(of: action) == SwitcherUses.key(of: same))
        #expect(SwitcherUses.key(of: action) == #"["c",{"a":"x","b":1.0}]"#)
        let now = 1_000_000.0
        let once = SwitcherUses.read(SwitcherUses.adding(action, to: [:], now: now))
        let twice = SwitcherUses.read(SwitcherUses.adding(action, to: once, now: now))
        let kept = try #require(twice[SwitcherUses.key(of: action)])
        #expect(kept == SwitcherUse(count: 2, at: now))
        let older = SwitcherUse(count: 2, at: now - 48 * 3600)
        #expect(kept.frecency(now: now) > older.frecency(now: now))
        #expect(SwitcherUses.read(.string("no")).isEmpty)
    }
}
