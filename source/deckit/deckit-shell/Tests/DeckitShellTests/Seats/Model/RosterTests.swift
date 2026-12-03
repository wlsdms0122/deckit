//
//  RosterTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Foundation
@testable import DeckitShell

// The roster, from cli/test/desktop.js's memberChecks on `ROSTER`: each `#expect` one of its checks on the same
// inputs, named as it.
@Suite("Roster")
struct RosterTests {
    // MARK: - Test
    @Test("a mod is told each seat as plain data in its order, under an id of the roster's own, and nothing else")
    func told() throws {
        // Given
        var roster = Roster()

        // When
        let both = roster.told([seat("local"), seat("s1", idle: true)])
        let ids = both.seats.map(\.id)
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(both)) as? [String: Any]

        // Then
        #expect(
            both.seats.map { Roster.Seat(id: "", name: $0.name, colour: $0.colour, idle: $0.idle) }
                == [
                    Roster.Seat(id: "", name: "user local", colour: "blue"),
                    Roster.Seat(id: "", name: "user s1", colour: "blue", idle: true),
                ]
                && object.map { Array($0.keys) } == ["seats"]
                && Set(ids).count == 2
                && ids.allSatisfy { !["local", "s1"].contains($0) }
                && roster.seatOf(both.seats[1].id) == "s1",
            "a mod is told each seat as plain data in its order, under an id of the roster's own, and nothing else"
        )
    }

    @Test("an id holds while its seat sits, names nothing once it left, and a seat that sits again has a new one")
    func held() {
        // Given
        var roster = Roster()
        let both = roster.told([seat("local"), seat("s1", idle: true)])

        // When
        let again = roster.told([seat("local"), seat("s1")])
        let alone = roster.told([seat("local")])
        let back = roster.told([seat("local"), seat("s1")])

        // Then
        #expect(
            again.seats[1].id == both.seats[1].id
                && alone.seats[0].id == both.seats[0].id
                && back.seats[1].id != both.seats[1].id
                && roster.seatOf(both.seats[1].id) == nil
                && roster.seatOf(back.seats[1].id) == "s1"
                && roster.seatOf("local") == nil,
            "an id holds while its seat sits, names nothing once it left, and a seat that sits again has a new one"
        )
    }

    // MARK: - Private
    private func seat(_ id: String, idle: Bool = false) -> Roster.Seat {
        Roster.Seat(id: id, name: "user \(id)", colour: "blue", idle: idle)
    }
}
