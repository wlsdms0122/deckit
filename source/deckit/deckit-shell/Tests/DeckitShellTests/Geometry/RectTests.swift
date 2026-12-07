//
//  RectTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

@Suite("Rect")
struct RectTests {
    @Test("a rect rounded takes each number to the nearest whole, a half up toward positive infinity")
    func rounded() {
        // Given
        let rect = Rect(x: 300.5, y: -0.5, width: 2.49, height: -1.5)

        // When
        let rounded = rect.rounded()

        // Then
        #expect(rounded == Rect(x: 301, y: 0, width: 2, height: -1))
    }
}
