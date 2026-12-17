//
//  WindowsTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitWeb
@testable import DeckitShell

// The windows of mod `a`'s page on a desktop over a stage that records what it is laid: a web page it shows apart,
// and windows of its own beside it, opened as the page asks through the passage, each content a page the test makes.
@Suite("Windows")
@MainActor
struct WindowsTests {
    // MARK: - Property
    private let identity = Identity()
    private let passage: Passage
    private let page: ModPage
    private let desktop: Desktop
    private let windows: Windows
    private let stage = RecordingStage()
    private let surfaces = [ModPage(), ModPage(), ModPage()]

    // MARK: - Initializer
    init() throws {
        let page = ModPage()
        let folder = FileManager.default.temporaryDirectory.appending(path: "windows-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: ["deckit.panel-windows"]))
        let desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        let surfaces = surfaces
        let allow: Overlay.AllowSurface = { _, name, opened in
            guard let index = Int(name.dropFirst("deckit-window-".count)) else { return false }
            opened(surfaces[index - 1])
            return true
        }
        windows = Windows(desktop: desktop, allowSurface: allow) { [page] one in one === page ? "a" : nil }
        try windows.bind(passage.layerChannels)
        self.page = page
        self.desktop = desktop
    }

    // MARK: - Test
    @Test("a press in a web page laid in a window's content, or apart in a window, is a press on that window")
    func pressed() async {
        // Given
        let shown = await open()
        // When
        windows.pressed(shown.laid)
        let first = keys()
        shown.apart.pressed()
        // Then
        #expect(
            [first, keys()] == [[1], [2]],
            "a press in a web page laid in a window's content, or apart in a window, is a press on that window"
        )
    }

    @Test("the machine's press in a page laid in a panel window's content reaches the panel window's mod")
    func pressedPanel() async {
        // Given
        let laid = ModPage()
        windows.placeOf = { [surfaces] one -> (over: AnyObject, frame: Rect)? in
            one === laid ? (over: surfaces[0], frame: Rect(x: 0, y: 0, width: 100, height: 30)) : nil
        }
        let opening = JSONValue.object([
            "name": .string("p1"),
            "level": .string("panel"),
            "width": .number(100),
            "height": .number(30)
        ])
        _ = await page.ask(Channels.ShellWindow.open.name, opening, sync: true)
        desktop.input(nil)
        let before = desktop.activation.mayActivate(Desktop.local, "a")
        // When
        windows.pressed(laid)
        // Then
        #expect(
            !before && desktop.activation.mayActivate(Desktop.local, "a"),
            "the machine's press in a page laid in a panel window's content reaches the panel window's mod"
        )
    }

    @Test("a page's dialog is the mod's of the window whose content it is, or of the page that shows it as a web page")
    func whose() async {
        // Given
        let shown = await open()
        let pages = [surfaces[0], shown.laid, shown.web, ModPage()]
        // When
        let owners = pages.map { one in windows.whose(one) }
        let ids = pages.map { one in windows.windowOf(one)?.id }
        // Then
        #expect(
            owners == [false, true, true].map { web in PageOwner(mod: "a", web: web) } + [nil],
            Comment(rawValue: "a page's dialog is the mod's of the window whose content it is, or of the page that "
                + "shows it as a web page")
        )
        #expect(ids == [1, 1, 2, nil], "the window of a window's content, or of a web page laid or apart in it")
    }

    @Test("a dialog stands over its window's content, or a laid page's rect in it")
    func dialogsStand() async {
        // Given
        let shown = await open()
        // When
        let asked = ask([surfaces[0], shown.laid, shown.web, ModPage()])
        // Then
        let content = [1, 2].map(contentOf)
        let laid = Rect(x: 10, y: content[0].y + 10, width: 100, height: 80)
        #expect(
            asked == [true, true, true, false]
                && standing(1) == [Standing(1, content[0], true), Standing(2, laid, false)]
                && standing(2) == [Standing(3, content[1], true)],
            Comment(rawValue: "a dialog stands over its window's content, or a laid page's rect in it, and only one "
                + "in no window is refused")
        )
    }

    @Test("a laid page's dialog moves with it to the window it is laid in now, and is gone once withdrawn")
    func dialogsMove() async {
        // Given
        let shown = await open()
        _ = ask([surfaces[0], shown.laid, shown.web, ModPage()])
        // When
        shown.layIn(3)
        desktop.pagePlaced()
        let moved = [1, 3].map { id in standing(id).map(\.ask) }
        for ask in [1, 2, 3] { desktop.withdrawDialog(ask) }
        // Then
        #expect(
            moved == [[1], [2]] && [1, 2, 3].allSatisfy { id in standing(id).isEmpty },
            "a laid page's dialog moves with it to the window it is laid in now, and is gone once withdrawn"
        )
    }

    @Test("a page that lays no content of its own has a surface in its window, closed with the window at its end")
    func surface() async {
        // Given
        desktop.input("a")
        page.laysContent = false
        let opening = JSONValue.object(["name": .string("w"), "level": .string("normal")])
        // When
        _ = await page.ask(Channels.ShellWindow.open.name, opening, sync: true)
        let shown = surfacesLaid()
        let open = desktop.windowsNow().map(\.id)
        passage.page(page, ended: .destroyed)
        // Then
        #expect(
            shown.count == 1 && open == [1] && shown.allSatisfy(\.isClosed) && desktop.windowsNow().isEmpty
                && surfacesLaid().isEmpty,
            "a page that lays no content of its own has a surface in its window, closed with the window at its end"
        )
    }

    // MARK: - Private
    // Where a dialog stands in its window: its ask, its rect and whether it covers the whole content.
    private struct Standing: Equatable {
        let ask: Int
        let rect: Rect
        let whole: Bool

        init(_ ask: Int, _ rect: Rect, _ whole: Bool) {
            self.ask = ask
            self.rect = rect
            self.whole = whole
        }
    }

    // As `webPageChecks` opens them: windows 1 and 3 of the mod's own, opened through the passage, and a web page apart
    // in window 2; and a web page laid in window 1's content at (10, 10), 100 by 80, which `layIn` lays in another's.
    private func open() async -> (laid: ModPage, web: ModPage, apart: WebApart, layIn: (Int) -> Void) {
        desktop.input("a")
        let laid = ModPage()
        let web = ModPage()
        var laidIn = 1
        windows.pageFor = { [page] one in one === laid || one === web ? page : nil }
        let frame = Rect(x: 10, y: 10, width: 100, height: 80)
        windows.placeOf = { [surfaces] one -> (over: AnyObject, frame: Rect)? in
            guard one === laid else { return nil }

            return (over: surfaces[laidIn - 1], frame: frame)
        }
        let opening = { (name: String) in
            JSONValue.object([
                "name": .string(name),
                "level": .string("normal"),
                "width": .number(300),
                "height": .number(200)
            ])
        }
        _ = await page.ask(Channels.ShellWindow.open.name, opening("w1"), sync: true)
        let apart = WebApart(view: NSView(), page: web, embedder: page, title: "web-apart") {}
        windows.show(apart)
        _ = await page.ask(Channels.ShellWindow.open.name, opening("w3"), sync: true)

        return (laid, web, apart, { id in laidIn = id })
    }

    // Dialogs 1, 2, ... of `pages` asked, each where its page shows: whether each is up.
    private func ask(_ pages: [ModPage]) -> [Bool] {
        pages.enumerated().map { at, one in
            desktop.askDialog(
                at + 1,
                at: { [windows] in windows.windowOf(one) },
                kind: .confirm,
                message: "Sure?",
                value: "",
                from: "A"
            )
        }
    }

    // The dialogs up in window `id`, as the stage lays them.
    private func standing(_ id: Int) -> [Standing] {
        dialogs().filter { $0.window == id }.map { dialog in Standing(dialog.ask, dialog.rect, dialog.whole) }
    }

    // The content of window `id`, from its frame's top left.
    private func contentOf(_ id: Int) -> Rect {
        let frame = desktop.windowsNow().first { $0.id == id }?.frame ?? Rect(x: 0, y: 0, width: 0, height: 0)
        return Layout.contentOf(Rect(x: 0, y: 0, size: frame.size), bar: Layout.Bar(style: .titled))
    }

    // The dialogs up as the stage lays them.
    private func dialogs() -> [Dialog<Int, Int>] {
        stage.laid.flatMap { layer -> [Dialog<Int, Int>] in
            guard case let .page(page, _, _, _, _, _) = layer, let view = page as? WindowDialog else { return [] }
            return view.dialogs
        }
    }

    // The surfaces laid as windows' contents of pages that lay none of their own.
    private func surfacesLaid() -> [SurfaceView] {
        stage.laid.compactMap { layer in
            guard case let .page(page, _, _, _, _, _) = layer else { return nil }

            return page as? SurfaceView
        }
    }

    private func keys() -> [Int] {
        desktop.windowsNow().filter(\.key).map(\.id)
    }
}
