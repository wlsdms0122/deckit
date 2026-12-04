//
//  SpaceTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

@Suite("Space")
@MainActor
struct SpaceTests {
    // MARK: - Property
    private let desktop = Desktop(
        stage: RecordingStage(),
        machine: RecordingMachine(),
        overlay: Overlay { _, _, _ in false },
        state: KeptState(folder: "shell")
    )

    // MARK: - Test
    @Test("a space added is last in the order, its listeners told once")
    func added() {
        // Given
        var heard = 0
        desktop.onSpacesChange { heard += 1 }
        window(1, mod: "mod-a")
        let before = heard
        // When
        let id = desktop.addSpace("Work")
        // Then
        #expect(id == "2", "the next id")
        #expect(heard == before + 1, "told once")
        #expect(desktop.spacesNow().spaces.map(\.name) == ["Desktop", "Work"], "listed last")
        #expect(rows() == [["1", "local", "1"], ["2", "", ""]], "the seat and the window in the first space")
    }

    @Test("a window opens in the space of the seat its mod acts for, the local seat's for none, and a seat sits there")
    func opensInSpace() {
        // Given
        desktop.addSpace("Work")
        window(1, mod: "mod-a")
        // When
        desktop.go("mod-a", to: "2")
        window(2, mod: "mod-b")
        desktop.sit("s1", name: "Ann")
        // Then
        #expect(ids(Desktop.local) == [2], "the local seat sees the window of its space")
        #expect(ids("s1") == [2], "the seat sat sees it too")
        #expect(rows() == [["1", "", "1"], ["2", "local,s1", "2"]], "the window and both seats in the second space")
    }

    @Test("a window moved to another space leaves the seats there with no key window")
    func moved() {
        // Given
        desktop.addSpace("Work")
        desktop.go("mod-a", to: "2")
        window(2, mod: "mod-b")
        desktop.sit("s1", name: "Ann")
        desktop.pressed(by: "s1", 2)
        // When
        let done = desktop.moveWindow(2, to: "1")
        // Then
        #expect(done, "a normal window open")
        #expect(desktop.moveWindow(9, to: "1") == false, "no window of that id")
        #expect(ids(Desktop.local).isEmpty && ids("s1").isEmpty, "on no screen of the second space")
        #expect(!desktop.isKey(2, for: nil), "key for no seat")
    }

    @Test("a seat reads the seats of its space alone, and the host window following a seat shows its space")
    func readPerSpace() {
        // Given
        desktop.addSpace("Work")
        desktop.setBackground("2", "#102030")
        desktop.sit("s1", name: "Ann")
        desktop.pressKey("nextSpace", by: "s1")
        // When
        let local = desktop.seatsRead(Desktop.local).map(\.id)
        let other = desktop.seatsRead("s1").map(\.id)
        let shown = desktop.shownSpace
        _ = desktop.follow("s1")
        // Then
        #expect(local == [Desktop.local] && other == ["s1"], "the seats of the space each is in")
        #expect(desktop.seatsRead().map(\.id) == [Desktop.local, "s1"], "every seat")
        #expect(shown?.id == "1" && shown?.background == nil, "the local seat's space shown")
        #expect(desktop.shownSpace?.background == "#102030", "the followed seat's space shown")
    }

    @Test("a space removed sends its windows and seats to the space before it, and the one space there is stays")
    func removed() {
        // Given
        desktop.addSpace("Work")
        desktop.go("mod-a", to: "2")
        window(2, mod: "mod-b")
        desktop.sit("s1", name: "Ann")
        // When
        let done = desktop.removeSpace("2")
        // Then
        #expect(done, "removed")
        #expect(rows() == [["1", "local,s1", "2"]], "its window and seats in the first space")
        #expect(desktop.removeSpace("1") == false, "the one space stays")
    }

    @Test("Next Space and Previous Space take the seat to the space beside its own, and nowhere past either end")
    func keys() {
        // Given
        desktop.addSpace("Work")
        desktop.sit("s1", name: "Ann")
        // When
        let next = desktop.pressKey("nextSpace", by: "s1")
        let past = spaceOf("s1")
        desktop.pressKey("nextSpace", by: "s1")
        let end = spaceOf("s1")
        desktop.pressKey("previousSpace", by: "s1")
        // Then
        #expect(next, "a key of the shell's")
        #expect(past == "2" && end == "2", "the next space, and none past the last")
        #expect(spaceOf("s1") == "1" && spaceOf(Desktop.local) == "1", "back, the local seat where it was")
    }

    // MARK: - Private
    // Each space's id, the seats in it, and the ids of its windows.
    private func rows() -> [[String]] {
        desktop.spacesNow().spaces.map { space in
            [space.id, space.seats.joined(separator: ","), space.windows.map { String($0.id) }.joined(separator: ",")]
        }
    }

    private func ids(_ seat: String) -> [Int] {
        desktop.windowsNow(seat).map(\.id)
    }

    private func spaceOf(_ seat: String) -> String? {
        desktop.spacesNow().spaces.first { $0.seats.contains(seat) }?.id
    }

    private func window(_ id: Int, mod: String) {
        desktop.open(
            id,
            mod: mod,
            name: "w\(id)",
            page: nil,
            size: Size(width: 300, height: 200),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "w\(id)",
            activates: true
        )
    }
}
