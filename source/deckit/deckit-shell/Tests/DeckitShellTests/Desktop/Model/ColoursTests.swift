//
//  ColoursTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The colours, from cli/test/desktop.js's drawnChecks on `COLOURS`: each `#expect` one of its checks on the same
// inputs, named as it.
@Suite("Colours")
struct ColoursTests {
    // MARK: - Test
    @Test("a seat takes the first colour the fewest seats have, and gives it back as it leaves")
    func take() {
        // Given
        var colours = Colours<String>(["one", "two"])

        // When
        let took = ["a", "b", "c", "d"].map { colours.take($0) }
        colours.give("a")

        // Then
        #expect(
            took == ["one", "two", "one", "two"] && colours.take("e") == "one" && colours.of("a") == nil,
            "a seat takes the first colour the fewest seats have, and gives it back as it leaves"
        )
    }
}
