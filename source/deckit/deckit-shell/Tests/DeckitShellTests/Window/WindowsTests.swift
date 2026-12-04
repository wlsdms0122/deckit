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
    private let surfaces = [ModPage(), ModPage()]

    // MARK: - Initializer
    init() throws {
        let page = ModPage()
        let folder = FileManager.default.temporaryDirectory.appending(path: "windows-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: []))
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
    @Test("a press in a web page apart in a window is a press on that window")
    func pressedApart() {
        // Given
        desktop.input("a")
        let apart = WebApart(view: NSView(), page: ModPage(), embedder: page, title: "web-apart") {}
        windows.show(apart)
        desktop.open(
            2,
            mod: "a",
            name: "w2",
            page: page,
            size: Size(width: 300, height: 200),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(style: .titled),
            title: "",
            activates: true
        )
        desktop.setContent(2, ModPage())
        let before = keys()
        // When
        apart.pressed()
        // Then
        #expect(
            [before, keys()] == [[2], [1]],
            "a press in a web page apart in a window is a press on that window"
        )
    }

    @Test("a page's dialog is the mod's of the window whose content it is, or of the page that shows it as a web page")
    func whose() async throws {
        // Given
        desktop.input("a")
        _ = await page.ask(
            Channels.ShellWindow.open.name,
            .object(["name": .string("w1"), "level": .string("normal")]),
            sync: true
        )
        let web = ModPage()
        let apart = WebApart(view: NSView(), page: web, embedder: page, title: "web-apart") {}
        windows.show(apart)
        let lost = ModPage()
        // When
        let owners = [surfaces[0], web, lost].map { one in windows.whose(one) }
        let ids = [surfaces[0], web, lost].map { one in windows.windowOf(one) }
        // Then
        #expect(
            owners == [PageOwner(mod: "a", web: false), PageOwner(mod: "a", web: true), nil],
            Comment(rawValue: "a page's dialog is the mod's of the window whose content it is, or of the page that "
                + "shows it as a web page")
        )
        #expect(ids == [1, 2, nil], "the window of a window's content, or of a web page shown apart in it")
    }

    @Test("a web page apart's dialog stands over its window's content, and only one in no window is refused")
    func dialogOfApart() {
        // Given
        desktop.input("a")
        let web = ModPage()
        windows.show(WebApart(view: NSView(), page: web, embedder: page, title: "web-apart") {})
        // When
        let asked = [web, ModPage()].enumerated().map { at, one in
            desktop.askDialog(at + 1, of: windows.windowOf(one), kind: .confirm, message: "Sure?", value: "", from: "A")
        }
        // Then
        #expect(asked == [true, false], "a web page apart's dialog is up, and one of a page in no window refused")
        let frame = desktop.windowsNow().first { $0.id == 1 }?.frame
        let content = frame.map { frame in
            Layout.contentOf(Rect(x: 0, y: 0, size: frame.size), bar: Layout.Bar(style: .titled))
        }
        #expect(
            dialogs().map(\.rect) == content.map { [$0] },
            "a web page apart's dialog stands over its window's content"
        )
    }

    // MARK: - Private
    // The dialogs up as the stage lays them.
    private func dialogs() -> [Dialog<Int, Int>] {
        stage.laid.flatMap { layer -> [Dialog<Int, Int>] in
            guard case let .page(page, _, _, _, _, _) = layer, let view = page as? WindowDialog else { return [] }
            return view.dialogs
        }
    }

    private func keys() -> [Int] {
        desktop.windowsNow().filter(\.key).map(\.id)
    }
}
