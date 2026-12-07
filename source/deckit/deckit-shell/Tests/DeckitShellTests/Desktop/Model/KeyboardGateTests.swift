//
//  KeyboardGateTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

@Suite("KeyboardGate")
struct KeyboardGateTests {
    // The stage 0 holds the pages 1 and 2; 3 is in page 1, 4 in page 2.
    private static let parents = [1: 0, 2: 0, 3: 1, 4: 2]

    @Test("a page takes the keyboard as the desktop gives it, or as the machine presses it, and not as a seat does")
    func gate() {
        // Given
        func mayTake(_ view: Int, given: Int?, pressed: Int?) -> Bool {
            KeyboardGate.mayTake(view, given: given, pressed: pressed) { Self.parents[$0] }
        }

        // When, then
        #expect(
            mayTake(1, given: 1, pressed: nil) && mayTake(3, given: 1, pressed: nil),
            "the page given the keyboard takes it, and a view in it"
        )
        #expect(
            !mayTake(2, given: 1, pressed: nil) && !mayTake(2, given: nil, pressed: nil),
            "a page not given it does not, as a seat's press into it asks"
        )
        #expect(
            mayTake(2, given: 1, pressed: 4) && mayTake(2, given: 1, pressed: 2) && !mayTake(2, given: 1, pressed: 3),
            "a page the machine's press went down within takes it, another one not"
        )
    }
}
