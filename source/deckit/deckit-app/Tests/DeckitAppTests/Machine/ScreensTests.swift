//
//  ScreensTests.swift
//  DeckitAppTests
//
//  Created by JSilver on 12/16/26.
//

import Testing
import CoreGraphics
import DeckitShell
@testable import DeckitApp

// A display's frame, from the bottom left of the main display, from its top left.
@Suite("Screens")
struct ScreensTests {
    // MARK: - Test
    @Test("the main display's area under its menu bar starts at its top")
    func main() {
        // Given
        let frame = CGRect(x: 0, y: 0, width: 1440, height: 875)

        // When
        let area = Screens.area(of: frame, mainHeight: 900)

        // Then
        #expect(area == Rect(x: 0, y: 25, width: 1440, height: 875), "the area starts 25 under the main's top")
    }

    @Test("a display above the main one stands at a negative top, one to its left at a negative left")
    func others() {
        // Given
        let above = CGRect(x: 100, y: 900, width: 1920, height: 1080)
        let left = CGRect(x: -1280, y: 100, width: 1280, height: 800)

        // When
        let areas = [above, left].map { Screens.area(of: $0, mainHeight: 900) }

        // Then
        #expect(
            areas == [
                Rect(x: 100, y: -1080, width: 1920, height: 1080),
                Rect(x: -1280, y: 0, width: 1280, height: 800)
            ],
            "the displays stand above and to the left of the main one"
        )
    }
}
