//
//  AnchorTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Foundation
import Deck
@testable import DeckitShell

// The anchors a window's mod tells, from cli/test/desktop.js's anchoredChecks on ANCHOR: each `#expect` one of its
// checks on the same inputs, named as it.
@Suite("Anchor")
struct AnchorTests {
    // MARK: - Property
    private func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> [String: Any] {
        ["x": x, "y": y, "width": width, "height": height]
    }

    // MARK: - Test
    @Test("the anchors a window's mod tells are kept as an id, a rect and the mod that may bind, and nothing else")
    func held() {
        // Given
        var bigger = rect(100, 2, 60, 16)
        bigger["more"] = 1
        let told: [Any] = [["id": "clock", "rect": bigger, "mod": "clock", "extra": true]]

        // When, then
        #expect(
            Anchor.heldTo(.of(told))
                == [Anchor(id: "clock", rect: Rect(x: 100, y: 2, width: 60, height: 16), mod: "clock")]
                && Anchor.heldTo(.array([])) == []
        )
    }

    @Test("anchors of another shape, or with an id named twice, are none")
    func wrong() {
        // Given
        let wrong: [Any] = [
            NSNull(),
            "clock",
            ["id": "clock"],
            [NSNull()],
            [["id": "clock", "rect": rect(0, 0, 1, 1)]],
            [["id": "", "rect": rect(0, 0, 1, 1), "mod": "clock"]],
            [["id": 7, "rect": rect(0, 0, 1, 1), "mod": "clock"]],
            [["id": "clock", "rect": rect(0, 0, -1, 1), "mod": "clock"]],
            [["id": "clock", "rect": rect(0, .nan, 1, 1), "mod": "clock"]],
            [["id": "clock", "rect": [0, 0, 1, 1], "mod": "clock"]],
            [["id": String(repeating: "x", count: 129), "rect": rect(0, 0, 1, 1), "mod": "clock"]],
            [
                ["id": "clock", "rect": rect(0, 0, 1, 1), "mod": "clock"],
                ["id": "clock", "rect": rect(9, 0, 1, 1), "mod": "bell"]
            ]
        ]

        // When, then
        #expect(wrong.allSatisfy { Anchor.heldTo(.of($0)) == nil })
    }

    @Test("a view binds by the mod that tells the anchor and its id, and another shape is no name")
    func name() {
        // Given
        let none: [Any] = [
            NSNull(), "bar", [String: Any](), ["mod": "bar"], ["mod": "bar", "id": ""], ["mod": 7, "id": "clock"]
        ]

        // When, then
        #expect(
            Anchor.Name.of(.of(["mod": "bar", "id": "clock", "more": 1])) == Anchor.Name(mod: "bar", id: "clock")
                && none.allSatisfy { Anchor.Name.of(.of($0)) == nil }
        )
    }
}
