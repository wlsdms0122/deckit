//
//  WindowsTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Testing
import DeckitSystem
@testable import DeckitWeb
@testable import DeckitShell

// The windows of mod `a`'s page on a desktop over a stage that records what it is laid: a web page it shows apart,
// and a window of its own beside it.
@Suite("Windows")
@MainActor
struct WindowsTests {
    // MARK: - Property
    private let page: ModPage
    private let desktop: Desktop
    private let windows: Windows

    // MARK: - Initializer
    init() {
        let page = ModPage()
        let desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        windows = Windows(desktop: desktop, allowSurface: { _, _, _ in false }) { [page] one in
            one === page ? "a" : nil
        }
        self.page = page
        self.desktop = desktop
    }

    // MARK: - Test
    @Test("a press in a web page apart in a window is a press on that window")
    func pressedApart() {
        // Given
        desktop.input("a")
        let apart = WebApart(view: NSView(), embedder: page, title: "web-apart") {}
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

    // MARK: - Private
    private func keys() -> [Int] {
        desktop.windowsNow().filter(\.key).map(\.id)
    }
}
