//
//  StyleTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
@testable import DeckitShell

// The styles a page wears as the mods with `deckit.styles` declare them in their manifest field `styles`: of a mod's
// own id too, and none of a bundle that does not load.
@Suite("Style")
@MainActor
struct StyleTests {
    // MARK: - Property
    private let deckit = RecordingCatalog()
    private let sut = Style { _ in nil }

    // MARK: - Test
    @Test("a mod's page wears a style its mod declares for its own id")
    func own() async {
        // Given
        deckit.ids = ["a"]
        deckit.granted["a"] = [Style.permission]
        deckit.fields["a"] = [JSONName(Style.field): .object([JSONName("a"): .string("a.css")])]
        deckit.files["a/a.css"] = "a-own"

        // When
        sut.serve(deckit)
        await sut.settled()

        // Then
        #expect(sut.styles(of: "a") == ["a-own"], "a mod's page wears a style its mod declares for its own id")
    }

    @Test("a bundle that does not load is passed over")
    func broken() async {
        // Given
        deckit.ids = ["broken", "a"]
        deckit.broken = ["broken"]
        for id in deckit.ids {
            deckit.granted[id] = [Style.permission]
            deckit.fields[id] = [JSONName(Style.field): .object([JSONName(Style.everyPage): .string("all.css")])]
            deckit.files["\(id)/all.css"] = "\(id)-all"
        }

        // When
        sut.serve(deckit)
        await sut.settled()

        // Then
        #expect(
            sut.styles(of: nil) == ["a-all"] && sut.styles(of: "broken") == ["a-all"],
            "a bundle that does not load is passed over"
        )
    }
}
