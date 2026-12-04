//
//  SeatTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

// A seat's devices entering the desktop: each press hits what that seat sees, in its own order.
@Suite("Seat")
@MainActor
struct SeatTests {
    // MARK: - Property
    private let desktop = Desktop(
        stage: RecordingStage(),
        machine: RecordingMachine(),
        overlay: Overlay { _, _, _ in false },
        state: KeptState(folder: "shell")
    )

    // MARK: - Test
    @Test("a seat not at the desktop is refused not found")
    func notSeated() {
        // Given
        let event: [JSONName: JSONValue] = ["event": .string("key"), "type": .string("down")]
        // Then
        #expect(throws: CallError("the seat is not at the desktop", kind: "NOT_FOUND", stage: "call")) {
            try desktop.entered("s1", event)
        }
    }

    @Test("a seat's press lays the windows in its own order, those it minimized left out")
    func ownOrder() {
        // Given
        for id in [1, 2] { open(id) }
        desktop.sit("s1")
        // When
        desktop.pressed(by: "s1", 1)
        let front = desktop.layers(of: "s1").count
        desktop.click(1, .minimize, by: "s1")
        // Then
        #expect(desktop.windowsNow("s1").map(\.minimized) == [false, true], "s1 minimized window 1 alone")
        #expect(desktop.windowsNow().map(\.minimized) == [false, false], "the local seat minimized none")
        #expect(desktop.layers(of: "s1").count < front, "window 1 is left out of what s1 sees")
    }

    // MARK: - Private
    private func open(_ id: Int) {
        desktop.open(
            id,
            mod: "mod-a",
            name: "w\(id)",
            page: nil,
            size: Size(width: 720, height: 480),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "w\(id)",
            activates: true
        )
    }
}
