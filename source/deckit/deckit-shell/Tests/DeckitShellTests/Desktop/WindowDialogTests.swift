//
//  WindowDialogTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Testing
import DeckitSystem
@testable import DeckitShell

// The dialogs asked of a window's content, drawn over it on the desktop, over a stage that records what it is laid.
@Suite("WindowDialog")
@MainActor
struct WindowDialogTests {
    // MARK: - Property
    final class Page: StagePage {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
    }

    private let stage = RecordingStage()
    private let desktop: Desktop
    private let content = Page()

    // MARK: - Initializer
    init() {
        desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        desktop.input("mod-a")
        desktop.open(
            1,
            mod: "mod-a",
            name: "main",
            page: nil,
            size: Size(width: 720, height: 480),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "",
            activates: true
        )
        desktop.setContent(1, content)
    }

    // MARK: - Test
    @Test("a dialog of a window's content stands over its content, laid last, and one of no window is refused")
    func asked() throws {
        // When
        let nowhere = ask(1, of: nil)
        let closed = ask(1, of: 2)
        let up = ask(1)
        let twice = ask(1)
        // Then
        #expect([nowhere, closed, up, twice] == [false, false, true, false], "refused in no window, and asked twice")
        let (view, rect) = try #require(laid())
        #expect(stage.laid.last.flatMap(Self.page) === view, "the dialog is laid over the window's content and buttons")
        let frame = try #require(desktop.windowsNow().first?.frame)
        #expect(rect == frame, "laid at the window's frame")
        let content = Layout.contentOf(Rect(x: 0, y: 0, size: frame.size), bar: Layout.Bar())
        #expect(view.dialogs.map(\.rect) == [content], "standing over the content, from the window's top left")
        desktop.withdrawDialog(1)
        #expect(laid() == nil, "withdrawn, it is laid no more")
    }

    @Test("a dialog moves as its window is placed and stands over its content as the window is sized")
    func moved() throws {
        // Given
        _ = ask(1)
        // When
        desktop.move(1, by: Point(x: 10, y: 20))
        desktop.resize(1, Size(width: 400, height: 300))
        // Then
        let (view, rect) = try #require(laid())
        let frame = try #require(desktop.windowsNow().first?.frame)
        #expect(rect == frame, "laid at the window's frame where it is now")
        let content = Layout.contentOf(Rect(x: 0, y: 0, size: frame.size), bar: Layout.Bar())
        #expect(frame.width == 400 && view.dialogs.map(\.rect) == [content], "over the content as it is sized")
    }

    @Test("a dialog takes the keyboard of its key window, given back to the content once none is left")
    func keyboard() throws {
        // Given
        _ = ask(1)
        let (view, _) = try #require(laid())
        let window = NSWindow(
            contentRect: CGRect(x: -10_000, y: -10_000, width: 800, height: 600),
            styleMask: .borderless,
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        for one in [content.view, view] { window.contentView?.addSubview(one) }
        window.makeFirstResponder(content.view)
        // When
        _ = ask(2)
        let taken = window.firstResponder === view
        desktop.withdrawDialog(1)
        let kept = window.firstResponder === view
        desktop.withdrawDialog(2)
        // Then
        #expect(taken && kept, "it takes the keyboard, kept while a dialog is left")
        #expect(window.firstResponder === content.view, "the keyboard goes back to the content")
        #expect(!window.isVisible, "the window is never shown")
    }

    @Test("a key pressed to a dialog answers the one asked last, and edits a prompt's text, as dialogKeyed")
    func keyed() throws {
        // Given
        var answers: [String] = []
        desktop.onDialogAnswer = { ask, answer in answers.append("\(ask) \(answer)") }
        _ = ask(1, kind: .confirm)
        _ = ask(2, kind: .prompt)
        let (view, _) = try #require(laid())
        // When
        view.keyed(nil, "ab")
        view.keyed("Backspace", nil)
        view.keyed(nil, "c")
        view.keyed("Tab", nil)
        let typed = view.dialogs.last?.value
        view.keyed("Enter", nil)
        desktop.withdrawDialog(2)
        let escape = try #require(
            NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                characters: "\u{1b}",
                charactersIgnoringModifiers: "\u{1b}",
                isARepeat: false,
                keyCode: 53
            )
        )
        view.keyDown(with: escape)
        // Then
        #expect(typed == "ac", "text and Backspace edit the prompt's text, a key of no part does nothing")
        #expect(answers == ["2 text(\"ac\")", "1 flag(false)"], "Return answers the prompt, Escape the confirm")
    }

    @Test("a press on a dialog's button let go there answers it")
    func pressed() throws {
        // Given
        var answers: [String] = []
        desktop.onDialogAnswer = { ask, answer in answers.append("\(ask) \(answer)") }
        _ = ask(1, kind: .alert)
        let (view, _) = try #require(laid())
        let button = try #require(view.dialogs.first?.parts.buttons.first?.rect)
        let on = Point(x: button.x + 1, y: button.y + 1)
        let beside = Point(x: button.x, y: button.y - 1)
        // When
        view.pressed(beside, beside)
        view.pressed(on, beside)
        view.pressed(on, on)
        // Then
        #expect(answers == ["1 flag(true)"], "beside the button, or let go off it, answers nothing; on it OK")
    }

    // MARK: - Private
    private func ask(_ ask: Int, of id: Int? = 1, kind: Dialog<Int, Int>.Kind = .alert) -> Bool {
        desktop.askDialog(ask, at: { id.map { id in (id, nil) } }, kind: kind, message: "Sure?", value: "", from: "A")
    }

    // The dialogs' view laid and its rect, or nil.
    private func laid() -> (view: WindowDialog, rect: Rect)? {
        stage.laid.lazy.compactMap { layer -> (view: WindowDialog, rect: Rect)? in
            guard case let .page(page, rect, _, _, _, _) = layer, let view = page as? WindowDialog else { return nil }
            return (view, rect)
        }.first
    }

    private static func page(_ layer: Stage.Layer) -> AnyObject? {
        guard case let .page(page, _, _, _, _, _) = layer else { return nil }
        return page
    }
}
