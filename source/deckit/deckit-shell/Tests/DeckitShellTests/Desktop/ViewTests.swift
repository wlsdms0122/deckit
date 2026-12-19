//
//  ViewTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

@Suite("View")
@MainActor
struct ViewTests {
    // MARK: - Property
    private let stage: RecordingStage
    private let desktop: Desktop

    // MARK: - Initializer
    init() {
        let stage = RecordingStage()
        self.stage = stage
        desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
    }

    // MARK: - Test
    @Test("a view opened where its mod acts for no seat is on no screen and told not shown")
    func forNobody() {
        // Given
        desktop.sit("s1", name: "Ann")
        // When
        view(5)
        // Then
        #expect(on(5) == [], "no seat's screen")
        #expect(desktop.state(of: 5)?.shown == false, "told not shown")
    }

    @Test("a view opened with activates false is on every seat's screen")
    func forEvery() {
        // Given
        desktop.sit("s1", name: "Ann")
        // When
        view(5, activates: false)
        // Then
        #expect(on(5) == [Desktop.local, "s1"], "every seat's screen")
        #expect(desktop.state(of: 5)?.shown == true, "told shown")
    }

    @Test("a view is shown by activation for the seat its mod acts for alone")
    func byActivation() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        desktop.pressed(by: "s1", 1)
        // When
        view(5)
        // Then
        #expect(on(5) == ["s1"], "the screen of the seat whose input reached its mod")
        #expect(desktop.panelsNow().map(\.id) == [5], "on some seat's screen")
    }

    @Test("toggle puts away a view shown for the seat, shows it again, and does nothing where its mod acts for none")
    func toggle() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        view(6, mod: "mod-b")
        desktop.pressed(by: "s1", 1)
        view(5)
        // When
        desktop.toggle(5)
        let away = on(5)
        desktop.toggle(5)
        desktop.toggle(6)
        // Then
        #expect(away == [], "put away for s1")
        #expect(on(5) == ["s1"], "shown again for s1")
        #expect(on(6) == [], "mod-b acts for no seat")
    }

    @Test("a view shown for a seat by activation puts away the one that was")
    func putsAway() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        desktop.pressed(by: "s1", 1)
        view(5)
        // When
        view(6, place: .topLeft)
        // Then
        #expect(on(5) == [] && on(6) == ["s1"], "one view a seat")
    }

    @Test("the toggle is for the seat whose input reached the mod last")
    func lastInput() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        desktop.sit("s2", name: "Bo")
        view(5)
        desktop.pressed(by: "s1", 1)
        desktop.pressed(by: "s2", 1)
        // When
        desktop.toggle(5)
        // Then
        #expect(on(5) == ["s2"], "s2 pressed last")
    }

    @Test("a view shown for a seat is put away as the seat leaves")
    func leaves() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        desktop.pressed(by: "s1", 1)
        view(5)
        // When
        desktop.leave("s1")
        // Then
        #expect(on(5) == [], "on no screen")
        #expect(desktop.state(of: 5)?.shown == false, "told not shown")
    }

    @Test("a press down outside a view shown for two seats puts it away for that seat alone, key for the other")
    func pressOutside() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        desktop.sit("s2", name: "Bo")
        desktop.pressed(by: "s1", 1)
        view(5)
        desktop.pressed(by: "s2", 1)
        desktop.toggle(5)
        let both = on(5)
        // When
        desktop.pressedDesktop(by: "s1")
        // Then
        #expect(both == ["s1", "s2"], "shown for the second seat too")
        #expect(on(5) == ["s2"], "put away for s1 alone")
        #expect(desktop.isKey(5, for: "s2") && !desktop.isKey(5, for: "s1"))
        #expect(desktop.state(of: 5)?.shown == true, "told shown")
    }

    @Test("Escape left unhandled puts a view away for the seat that pressed it there, and no other key does")
    func escape() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        desktop.sit("s2", name: "Bo")
        desktop.pressed(by: "s1", 1)
        view(5)
        // When
        let others = [
            desktop.escaped("KeyA", plain: true, by: "s1"),
            desktop.escaped("Escape", plain: false, by: "s1"),
            desktop.escaped("Escape", plain: true, by: "s2")
        ]
        let kept = on(5)
        let escaped = desktop.escaped("Escape", plain: true, by: "s1")
        // Then
        #expect(others == [false, false, false] && kept == ["s1"])
        #expect(escaped && on(5) == [], "put away for s1")
        #expect(!desktop.escaped("Escape", plain: true, by: "s1"), "none is left to put away")
    }

    @Test("a window that becomes a seat's key window puts its view away")
    func newKey() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        desktop.pressed(by: "s1", 1)
        view(5)
        let shown = on(5)
        // When
        window(2)
        // Then
        #expect(shown == ["s1"])
        #expect(desktop.windowsNow("s1").first(where: \.key)?.id == 2, "window 2 is s1's key window")
        #expect(on(5) == [], "put away")
    }

    @Test("an overlay window given the local seat's keyboard tells its content it is key, and resigns at a press out")
    func overlayKey() {
        // Given
        var told: [Bool] = []
        desktop.onState = { id, state in if id == 9 { told.append(state.key) } }
        window(1)
        desktop.pressed(by: Desktop.local, 1)
        // When
        desktop.openFloating(9, mod: "mod-a", name: "f", size: Size(width: 200, height: 100), activates: true)
        desktop.setContent(9, DesktopTests.Page())
        let given = told
        desktop.pressedDesktop(by: Desktop.local)
        // Then
        #expect(given == [true], "told key as its content is set")
        #expect(told == [true, false], "resigned at the press out")
        #expect(!desktop.isKey(9, for: nil))
    }

    @Test("a view shown for a seat by activation lies over a view at a place opened after it, on that seat's screen")
    func overPlace() {
        // Given
        window(1)
        desktop.sit("s1", name: "Ann")
        desktop.sit("s2", name: "Bo")
        desktop.pressed(by: "s1", 1)
        view(5)
        // When
        view(7, mod: "mod-b", activates: false)
        // Then
        #expect(desktop.panelsNow("s1").map(\.id) == [7, 5], "bottom to top")
        #expect(desktop.panelsNow("s2").map(\.id) == [7])
    }

    @Test("a view shown for the local seat is put away as the local seat begins to follow another")
    func follow() {
        // Given
        window(1)
        desktop.pressed(by: Desktop.local, 1)
        view(5)
        let shown = on(5)
        desktop.sit("s1", name: "Ann")
        // When
        let following = desktop.follow("s1")
        // Then
        #expect(shown == [Desktop.local])
        #expect(following && on(5) == [], "put away")
    }

    @Test("the machine's press on the stage where no page lies is the local seat's press on the desktop")
    func stagePressed() {
        // Given
        window(1)
        desktop.pressed(by: Desktop.local, 1)
        view(5)
        let shown = on(5)
        // When
        stage.press(at: Point(x: 600, y: 700))
        // Then
        #expect(shown == [Desktop.local] && on(5) == [], "put away for the local seat")
    }

    @Test("a press down on the desktop ends what a seat handed: no toggle nor show that follows shows it the view")
    func desktopEnds() {
        // Given
        window(1, mod: "mod-b")
        desktop.sit("s1", name: "Ann")
        desktop.sit("s2", name: "Bo")
        desktop.pressed(by: "s2", 1)
        desktop.request(from: "mod-b", to: "mod-a")
        view(5)
        let shown = on(5)
        // When
        desktop.pressedDesktop(by: "s2")
        let put = on(5)
        desktop.toggle(5)
        desktop.show(5)
        // Then
        #expect(shown == ["s2"], "shown for the seat that handed it")
        #expect(put == [], "put away")
        #expect(on(5) == [], "shown for nobody after")
    }

    @Test("a move, resize, button or double click by the hand is the local seat's press: it puts the view away")
    func byHand() {
        // Given
        window(1)
        desktop.press(1)
        view(5)
        let gestures: [() -> Void] = [
            { self.desktop.move(1, by: Point(x: 10, y: 0)) },
            { self.desktop.resize(1, edge: .right, by: Point(x: 10, y: 0)) },
            { self.desktop.click(1, .zoom) },
            { self.desktop.doubleClick(1) }
        ]
        var gestured: [String] = []
        // When
        for gesture in gestures {
            if on(5).isEmpty { desktop.toggle(5) }
            let shown = on(5)
            gesture()
            gestured.append("\(shown.joined(separator: ","))>\(on(5).joined(separator: ","))")
        }
        // Then
        #expect(gestured == Array(repeating: "\(Desktop.local)>", count: 4))
    }

    // The seats on whose screens `id` is, in the order they sat.
    private func on(_ id: Int) -> [String] {
        desktop.seated.map(\.id).filter { seat in desktop.panelsNow(seat).contains { $0.id == id } }
    }

    private func window(_ id: Int, mod: String = "mod-a") {
        desktop.open(
            id,
            mod: mod,
            name: "w\(id)",
            page: nil,
            size: Size(width: 720, height: 480),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "w\(id)",
            activates: true
        )
    }

    private func view(_ id: Int, mod: String = "mod-a", place: Anchored.Place = .topRight, activates: Bool = true) {
        desktop.openPanel(
            id,
            mod: mod,
            name: "v\(id)",
            size: Size(width: 320, height: 240),
            place: place,
            activates: activates
        )
    }
}
