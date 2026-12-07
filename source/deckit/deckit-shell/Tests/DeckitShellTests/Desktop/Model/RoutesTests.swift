//
//  RoutesTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Foundation
import Deck
@testable import DeckitShell

// Where a seat's events go, from cli/test/desktop.js's routeChecks: each `#expect` one of its checks on the same
// inputs, named as it.
@Suite("Routes")
struct RoutesTests {
    // MARK: - Test
    @Test("each kind of event has its route by the table, and what is no kind has none")
    func route() {
        // Given
        let events: [Any] = ["pointer", "key", "text", "clipboard", "act"].map { ["event": $0] } + [[String: Any]()]

        // When, then
        #expect(
            events.map { Routes.routeOf(.of($0))?.rawValue ?? "" }
                == ["place", "keyboard", "keyboard", "keyboard", "", ""]
                && Routes.routeOf(.null) == nil
        )
    }

    @Test("a pointer's place is a point or a ref, never both and never neither")
    func place() {
        // Given
        let none: [[String: Any]] = [[:], ["x": 1], ["x": 1, "y": 2, "ref": "4.2"], ["ref": ""], ["x": "1", "y": 2]]

        // When, then
        #expect(
            Routes.placeOf(.of(["x": 1, "y": 2])) == .point && Routes.placeOf(.of(["ref": "4.2"])) == .ref
                && none.allSatisfy { Routes.placeOf(.of($0)) == nil }
        )
    }

    @Test("a count is an integer of 0 or more: the first key that holds another is named, one left out is none")
    func count() {
        #expect(
            Routes.noCount(.of(["text": 0, "depth": 30]), ["text", "depth", "items"]) == nil
                && Routes.noCount(.of(["since": NSNull()]), ["since"]) == nil
                && Routes.noCount(.of(["text": 3, "depth": -1, "items": -2]), ["text", "depth", "items"]) == "depth"
                && Routes.noCount(.of(["count": 1.5]), ["button", "count"]) == "count"
                && Routes.noCount(.of(["button": "0"]), ["button"]) == "button"
        )
    }

    @Test("an event at a ref waits, and so does any that enters behind one that waits, but never the machine's own")
    func wait() {
        #expect(
            Routes.waits(ref: "4.2", carried: false, waiting: false)
                && Routes.waits(ref: nil, carried: false, waiting: true)
                && !Routes.waits(ref: nil, carried: false, waiting: false)
                && !Routes.waits(ref: nil, carried: true, waiting: true)
        )
    }

    @Test("a move with no button held only moves, and a window comes forward only where another covers the place")
    func hover() {
        #expect(
            Routes.hovers(type: "move", buttons: []) && !Routes.hovers(type: "move", buttons: [0])
                && !Routes.hovers(type: "down", buttons: [])
                && Routes.raises(1, reached: 3) && !Routes.raises(1, reached: 1)
                && !Routes.raises(1, reached: nil) && !Routes.raises(nil, reached: 3)
        )
    }

    @Test("a page has one pointer, placed by the last move of any seat, and a seat's move leaves the pages it placed")
    func hovered() {
        // Given
        let placed: [(page: String, seat: String)] = [("a", "s1"), ("b", "s2")]

        // When
        let into = Routes.hovered(placed, seat: "s1", page: "b")
        let off = Routes.hovered(into.placed, seat: "s1", page: nil)

        // Then
        #expect(
            into.placed.map { [$0.page, $0.seat] } == [["b", "s1"]] && into.left == ["a"] && off.placed.isEmpty
                && off.left == ["b"] && Routes.hovered(into.placed, seat: "s2", page: "a").left.isEmpty
        )
    }
}
