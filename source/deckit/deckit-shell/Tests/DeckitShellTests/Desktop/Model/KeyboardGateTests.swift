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
    // The stage 0 holds the pages 1 and 2; 3 is in page 1, 4 in page 2. 5 is a web page laid in page 1, 6 in it.
    private static let parents = [1: 0, 2: 0, 3: 1, 4: 2, 5: 1, 6: 5]
    private static let laid: Set<Int> = [5]

    // MARK: - Test

    @Test("a page takes the keyboard as the desktop gives it, or as the machine presses it, and not as a seat does")
    func gate() {
        // Given
        func mayTake(_ view: Int, given: Int?, pressed: Int?) -> Bool {
            Self.mayTake(view, given: given, pressed: pressed)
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

    @Test("a web page laid in a page takes the keyboard as it is given it or pressed, not as its page is given it")
    func laid() {
        // When, then
        #expect(
            !Self.mayTake(5, given: 1, pressed: nil) && !Self.mayTake(6, given: 1, pressed: nil),
            "a site focusing its own element takes no keyboard from the page it is laid in"
        )
        #expect(
            Self.mayTake(5, given: 5, pressed: nil) && Self.mayTake(5, given: 1, pressed: 6),
            "given the keyboard, or pressed in, it takes it"
        )
        #expect(!Self.mayTake(1, given: nil, pressed: 6), "a press in it gives the page it is laid in no keyboard")
    }

    // MARK: - Private
    private static func mayTake(_ view: Int, given: Int?, pressed: Int?) -> Bool {
        KeyboardGate.mayTake(
            view,
            given: given,
            pressed: pressed,
            parent: { parents[$0] },
            isLaid: { laid.contains($0) }
        )
    }
}
