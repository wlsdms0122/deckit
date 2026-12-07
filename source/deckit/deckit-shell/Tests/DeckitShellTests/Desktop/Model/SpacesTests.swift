//
//  SpacesTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The spaces, from cli/test/desktop.js's spaceChecks on `SPACES`: each `#expect` one of its checks on the same inputs,
// named as it, the steps run in its order.
@Suite("Spaces")
struct SpacesTests {
    // MARK: - Test
    @Test("the spaces there are at first, one added, one removed, and what is kept of them")
    func spaces() {
        // Given
        typealias Space = Spaces.Space
        var spaces = Spaces()
        let first = spaces.list

        // When, then
        let work = spaces.add("Work")
        let play = spaces.add("Play")
        #expect(
            first == [Space(id: "1", name: "Desktop", background: nil)] && work == "2" && play == "3"
                && spaces.list.last?.name == "Play" && spaces.beside("2", 1) == "3" && spaces.beside("3", 1) == nil,
            "there is one space at first, Desktop of the id 1, and one added is last, its id the count made"
        )

        let to = spaces.remove("1")
        spaces.reorder(["3", "2"])
        spaces.rename("2", "Mail")
        spaces.setBackground("3", "#123456")
        var again = Spaces(spaces.kept)
        let kept = again.list
        #expect(
            to == "2"
                && kept == [
                    Space(id: "3", name: "Play", background: "#123456"),
                    Space(id: "2", name: "Mail", background: nil)
                ]
                && again.add("Again") == "4",
            Comment(
                rawValue: "a space removed sends what is in it to the one after it where it is first, and the spaces "
                    + "and the count of their ids are kept"
            )
        )

        again.remove("3")
        again.remove("2")
        #expect(again.remove("4") == nil && again.list.count == 1, "the one space there is is not removed")
    }
}
