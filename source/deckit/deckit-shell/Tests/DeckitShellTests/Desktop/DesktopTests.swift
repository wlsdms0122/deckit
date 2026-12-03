//
//  DesktopTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Testing
@testable import DeckitShell

// The desktop over a stage that records what it is laid, with pages the test makes.
@Suite("Desktop")
@MainActor
struct DesktopTests {
    // MARK: - Property
    final class RecordingStage: DesktopStage {
        var size = Size(width: 1280, height: 800)
        private(set) var laid: [Stage.Layer] = []
        private var resized: [() -> Void] = []

        func lay(_ layers: [Stage.Layer]) {
            laid = layers
        }

        func whenResized(_ listener: @escaping () -> Void) -> () -> Void {
            resized.append(listener)
            return {}
        }

        func resize(_ size: Size) {
            self.size = size
            resized.forEach { $0() }
        }
    }

    final class Page: StagePage {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
    }

    private let stage = RecordingStage()
    private let desktop: Desktop

    // MARK: - Initializer
    init() {
        desktop = Desktop(stage: stage, overlay: Overlay { _, _, _ in false })
    }

    // MARK: - Test
    @Test("the pages are laid in the local seat's order, each mod's page under its front window")
    func laidInOrder() {
        // Given
        let (page, one, two) = (Page(), Page(), Page())
        // When
        open(1, page: page, size: Size(width: 720, height: 480))
        desktop.setContent(1, one)
        open(2, page: page, size: Size(width: 300, height: 200))
        desktop.setContent(2, two)
        desktop.press(1)
        // Then
        let laid = stage.laid.compactMap { layer -> String? in
            guard case let .page(laid, rect, _, input, _, _) = layer else { return nil }
            let name = laid === page ? "page" : laid === one ? "one" : "two"
            return "\(name) \(Int(rect.x)),\(Int(rect.y)),\(Int(rect.width)),\(Int(rect.height))"
                + (input == [] ? " none" : "")
        }
        #expect(
            laid == ["page 280,107,720,480 none", "two 304,179,300,152", "one 280,155,720,432"],
            "the pages are laid in the local seat's order, each mod's page under its front window"
        )
    }

    @Test("a window resigns key before another becomes key, and a window opens cascaded from the key window")
    func keyOrder() {
        // Given
        var told: [String] = []
        desktop.onState = { id, state in told.append("\(id) \(state.key)") }
        desktop.input("mod-a")
        open(1)
        desktop.setContent(1, Page())
        open(2, size: Size(width: 300, height: 200))
        // When
        desktop.setContent(2, Page())
        // Then
        let seen = desktop.windowsNow().map { "\($0.id) \(Int($0.frame.x)),\(Int($0.frame.y)) \($0.key)" }
        #expect(
            told == ["1 true", "1 false", "2 true"] && seen == ["1 280,107 false", "2 304,131 true"],
            "a window resigns key before another becomes key, and a window opens cascaded from the key window"
        )
    }

    @Test("a window of a mod that may not activate opens behind the key window, not key")
    func heldBack() {
        // Given
        desktop.input("mod-a")
        open(1)
        // When
        open(2, mod: "mod-b")
        // Then
        let seen = desktop.windowsNow().map { "\($0.id) \($0.key)" }
        #expect(seen == ["2 false", "1 true"], "a window of a mod that may not activate opens behind the key window")
    }

    @Test("a window opens where its mod left the window of its name, its frame forgotten with the mod's")
    func framesKept() {
        // Given
        open(1, size: Size(width: 300, height: 200))
        desktop.resize(1, Size(width: 400, height: 250))
        desktop.close(1)
        // When
        open(2, size: Size(width: 300, height: 200))
        let kept = desktop.windowsNow().first?.frame
        desktop.close(2)
        desktop.forgetFramesOf("mod-a")
        open(3, size: Size(width: 300, height: 200))
        // Then
        #expect(
            kept == Rect(x: 490, y: 200, width: 400, height: 250)
                && desktop.windowsNow().first?.frame == Rect(x: 490, y: 200, width: 300, height: 200)
                && !desktop.keepsFramesOf("mod-a"),
            "a window opens where its mod left the window of its name, its frame forgotten with the mod's"
        )
    }

    @Test("the desktop is as large as the stage, and keeps each title bar in reach as it shrinks")
    func asLargeAsTheStage() {
        // Given
        open(1)
        // When
        stage.resize(Size(width: 300, height: 100))
        // Then
        let frame = desktop.windowsNow().first?.frame
        #expect(
            frame == Rect(x: 236, y: 52, width: 720, height: 480),
            "the desktop is as large as the stage, and keeps each title bar in reach as it shrinks"
        )
    }

    // MARK: - Private
    private func open(_ id: Int, mod: String = "mod-a", page: Page? = nil, size: Size = Size(width: 720, height: 480)) {
        desktop.open(
            id,
            mod: mod,
            name: "main",
            page: page,
            size: size,
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "",
            activates: true
        )
    }
}
