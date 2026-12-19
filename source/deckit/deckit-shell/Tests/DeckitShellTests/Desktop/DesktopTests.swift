//
//  DesktopTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Testing
import DeckitSystem
@testable import DeckitShell

// The desktop over a stage that records what it is laid, with pages the test makes.
@Suite("Desktop")
@MainActor
struct DesktopTests {
    // MARK: - Property
    final class Page: StagePage {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
    }

    private let stage = RecordingStage()
    private let machine = RecordingMachine()
    private let desktop: Desktop

    // MARK: - Initializer
    init() {
        desktop = Desktop(
            stage: stage,
            machine: machine,
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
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
            guard case let .page(laid, rect, _, input, _, _) = layer, [page, one, two].contains(where: { $0 === laid })
            else { return nil }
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

    @Test("a request of a mod that may activate lets the mod asked open its window key, the active mod")
    func requestHands() {
        // Given
        desktop.input("mod-a")
        open(1)
        desktop.request(from: "mod-a", to: "mod-b")
        // When
        open(2, mod: "mod-b")
        // Then
        let seen = desktop.windowsNow().map { "\($0.id) \($0.key)" }
        #expect(seen == ["1 false", "2 true"], "the window of the mod asked opens in front, key")
        #expect(desktop.active() == "mod-b" && desktop.attention().isEmpty, "the mod asked is active and asks nothing")
    }

    @Test("a request of a mod that may not activate hands nothing")
    func requestHandsNothing() {
        // Given
        desktop.input("mod-a")
        open(1)
        desktop.request(from: "mod-c", to: "mod-b")
        // When
        open(2, mod: "mod-b")
        // Then
        let seen = desktop.windowsNow().map { "\($0.id) \($0.key)" }
        #expect(seen == ["2 false", "1 true"], "the window of the mod asked opens behind the key window")
        #expect(desktop.attention() == ["mod-b"], "the mod asked, held back, asks for attention")
    }

    @Test("the host's window is titled by the key window's mod as it changes, an overlay window's keyboard aside")
    func titled() {
        // Given
        var titled: [String?] = []
        desktop.onTitled = { mod in titled.append(mod) }
        desktop.input("mod-a")
        open(1)
        desktop.request(from: "mod-a", to: "mod-b")
        // When
        desktop.openFloating(2, mod: "mod-b", name: "f", size: Size(width: 200, height: 100), activates: true)
        let active = desktop.active()
        desktop.close(2)
        desktop.close(1)
        // Then
        #expect(active == "mod-b", "the overlay window has the keyboard, its mod active")
        #expect(titled == ["mod-a", nil], "titled by mod-a, kept while mod-b's overlay window has the keyboard")
    }

    @Test("a window opens where its mod left the window of its name, kept or not")
    func framesKept() {
        // Given
        open(1, size: Size(width: 300, height: 200))
        desktop.resize(1, Size(width: 400, height: 250))
        desktop.close(1)
        // When
        open(2, size: Size(width: 300, height: 200))
        let kept = desktop.windowsNow().first?.frame
        // Then
        #expect(
            kept == Rect(x: 490, y: 200, width: 400, height: 250) && desktop.keepsFramesOf("mod-a"),
            "a window opens where its mod left the window of its name, the state not read"
        )
    }

    @Test("a window follows a drag its content reports as it moves, and is left where it is let go")
    func reportedDrag() throws {
        // Given
        open(1)
        open(2)
        let from = try #require(desktop.windowsNow().first { $0.id == 1 }?.frame)
        // When
        desktop.move(1, .began, by: Point(x: 0, y: 0), pressed: Point(x: 100, y: 10))
        let pressed = desktop.windowsNow().last?.id
        desktop.move(1, .changed, by: Point(x: 60, y: 50))
        let moving = desktop.windowsNow().first { $0.id == 1 }?.frame
        desktop.move(1, .ended, by: Point(x: 90, y: 70))
        let left = desktop.windowsNow().first { $0.id == 1 }?.frame
        // Then
        #expect(pressed == 1, "the press brings the window in front")
        #expect(
            moving == Rect(x: from.x + 60, y: from.y + 50, size: from.size)
                && left == Rect(x: from.x + 90, y: from.y + 70, size: from.size),
            "the window follows the drag and is left where it is let go"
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

    @Test("a panel window stands in the bar on its material, never key, told its room as another opens beside it")
    func panelInBar() {
        // Given
        let content = Page()
        var told: [String] = []
        desktop.onState = { id, state in
            told.append("\(id) \(state.key) \(state.room.map { "\(Int($0.width))x\(Int($0.height))" } ?? "none")")
        }
        desktop.bar = 52
        open(1)
        let key = desktop.isKey(1)
        // When
        desktop.openPanel(2, mod: "mod-a", name: "p", size: Size(width: 120, height: 32))
        desktop.setContent(2, content)
        desktop.openPanel(3, mod: "mod-a", name: "q", size: Size(width: 60, height: 80))
        // Then
        let frame = Rect(x: 1152, y: 10, width: 120, height: 32)
        #expect(desktop.panelsNow().map(\.frame) == [frame, Rect(x: 1084, y: 0, width: 60, height: 52)])
        #expect(desktop.isKey(1) == key && !desktop.isKey(2), "the panel window is never key, nor takes the key")
        #expect(told == ["2 false 1264x52", "2 false 1196x52"], "the content is told its room as it changes")
        let laid = stage.laid.suffix(3).map { layer -> String in
            switch layer {
            case let .material(material, rect, radius, _): "\(material) \(rect == frame) \(Int(radius))"
            case let .page(page, rect, _, _, _, _): "page \(page === content) \(rect == frame)"
            case .hidden: "hidden"
            }
        }
        #expect(
            laid == ["popover true 16", "page true true", "popover false 26"],
            "each content lies on its material, over the windows"
        )
    }

    @Test("a panel window in a bar the host tells stands no higher than the bar, its room after the host's controls")
    func panelInToldBar() {
        // Given
        var rooms: [String] = []
        desktop.onState = { _, state in
            rooms.append(state.room.map { "\(Int($0.width))x\(Int($0.height))" } ?? "none")
        }
        // When
        desktop.controls = 92
        desktop.bar = 28
        desktop.openPanel(1, mod: "mod-a", name: "p", size: Size(width: 120, height: 40))
        desktop.setContent(1, Page())
        // Then
        #expect(desktop.panelsNow().map(\.frame) == [Rect(x: 1152, y: 0, width: 120, height: 28)])
        #expect(rooms.last == "1172x28")
    }

    @Test("a view stands at its place over the panel windows in the bar, listed after them, never key, with no room")
    func viewAtPlace() {
        // Given
        let content = Page()
        var told: [String] = []
        desktop.onState = { id, state in told.append("\(id) \(state.key) \(state.room == nil)") }
        desktop.bar = 52
        // When
        desktop.openPanel(
            1,
            mod: "mod-a",
            name: "v",
            size: Size(width: 320, height: 240),
            place: .topRight,
            activates: false
        )
        desktop.setContent(1, content)
        desktop.openPanel(2, mod: "mod-a", name: "p", size: Size(width: 120, height: 32))
        // Then
        let frame = Rect(x: 952, y: 60, width: 320, height: 240)
        #expect(desktop.panelsNow().map(\.name) == ["p", "v"])
        #expect(desktop.panelsNow().last?.frame == frame)
        #expect(told == ["1 false true"], "the view is told it has no room")
        let laid = stage.laid.suffix(2).map { layer -> String in
            switch layer {
            case let .material(_, rect, radius, _): "material \(rect == frame) \(Int(radius))"
            case let .page(page, rect, _, _, _, _): "page \(page === content) \(rect == frame)"
            case .hidden: "hidden"
            }
        }
        #expect(laid == ["material true 12", "page true true"], "the view lies over the panel window in the bar")
    }

    @Test("an overlay window floats in the machine's window, takes the keyboard by a press, moves, sizes and sinks")
    func floating() throws {
        // Given
        let content = Page()
        var told: [String] = []
        desktop.onState = { id, state in
            told.append("\(id) \(state.key) \(Int(state.width))x\(Int(state.height)) \(state.titleBar == nil)")
        }
        open(1)
        desktop.press(1)
        // When
        desktop.openFloating(2, mod: "mod-b", name: "f", size: Size(width: 200, height: 100), activates: true)
        desktop.setContent(2, content)
        let opened = desktop.floatingNow()
        desktop.press(2)
        let pressed = (desktop.isKey(1), desktop.isKey(2), desktop.active())
        desktop.minimize(2)
        desktop.zoom(2)
        desktop.move(2, by: Point(x: 10, y: 20))
        desktop.resize(2, Size(width: 300, height: 300))
        let seen = desktop.floatingNow()
        let laid = try #require(machine.floated[2]).laid
        desktop.close(2)
        // Then
        let frame = { (seen: [Desktop.Seen]) in seen.map { "\($0.frame) \($0.key) \($0.minimized)" } }
        #expect(
            frame(opened) == ["\(Rect(x: 620, y: 180, width: 200, height: 100)) false false"],
            "centred a fifth down, not key where its mod may not activate"
        )
        #expect(pressed == (false, true, "mod-b"), "a press gives it the keyboard and its mod the desktop")
        #expect(
            frame(seen) == ["\(Rect(x: 630, y: 200, width: 300, height: 300)) true false"],
            "never minimized nor zoomed, moved, then sized by its top left"
        )
        let fills = laid.map { layer -> Bool in
            guard case let .page(page, rect, _, _, _, _) = layer else { return false }
            return page === content && rect == Rect(x: 0, y: 0, width: 300, height: 300)
        }
        #expect(fills == [true], "its content fills the stage the machine's window holds")
        #expect(told == ["2 false 200x100 true", "2 true 200x100 true", "2 true 300x300 true"])
        let asked = ["float 2 620,180 200x100", "place 2 630,200 200x100", "place 2 630,200 300x300", "sink 2"]
        #expect(machine.asked == asked, "the machine floats it, places it as it moves and sizes, and sinks it")
        #expect(desktop.isKey(1) && desktop.floatingNow().isEmpty, "closed, it sinks and the key window is key again")
    }

    @Test("a key sent to the machine's window of an overlay window given the keyboard reaches its surface's input")
    func floatingTakesKeys() async throws {
        // Given
        let held = HostWindow(kind: .floating, size: CGSize(width: 200, height: 100), title: "", activates: false)
        defer { held.close() }
        let surface = SurfaceView(id: 7, carrier: nil) { _, _ in }
        var heard: [String] = []
        surface.onInput = { told, seat in
            if case let .string(type)? = told["type"] { heard.append("\(type) \(seat)") }
            return true
        }
        held.window.contentView?.addSubview(surface.view)
        open(1)
        desktop.press(1)
        // When
        desktop.openFloating(2, mod: "mod-b", name: "f", size: Size(width: 200, height: 100), activates: true)
        desktop.setContent(2, surface)
        desktop.press(2)
        let event = try #require(
            NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: held.window.windowNumber,
                context: nil,
                characters: "a",
                charactersIgnoringModifiers: "a",
                isARepeat: false,
                keyCode: 0
            )
        )
        held.window.sendEvent(event)
        try await Task.sleep(for: .milliseconds(100))
        // Then
        #expect(held.window.firstResponder === surface.view, "the overlay's content has its window's keyboard")
        #expect(heard == ["keyDown \(Desktop.local)"], "the key reaches the surface's input as the local seat's")
        desktop.close(2)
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
