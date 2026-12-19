//
//  PointerButtonTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import Testing
@testable import DeckitKit

// A surface takes the pointer's buttons as a seat and the web number them: 0 the primary, 1 the middle, 2 the
// secondary.
@Suite("PointerButton")
@MainActor
struct PointerButtonTests {
    // MARK: - Public
    @Test("a surface takes a seat's secondary button as the secondary, the middle and any other as an other")
    func seatNumbers() {
        // When
        let down = [0, 1, 2, 3].map { button in SurfaceSource.pointer("down", button: button) }
        let up = SurfaceSource.pointer("up", button: 2)
        let drag = SurfaceSource.pointer("drag", button: 2)
        let none = SurfaceSource.pointer("press", button: 0)

        // Then
        #expect(down == [.leftMouseDown, .otherMouseDown, .rightMouseDown, .otherMouseDown])
        #expect(up == .rightMouseUp && drag == .rightMouseDragged && none == nil)
    }
}
