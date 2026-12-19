//
//  SurfaceModifiersTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// A change of the modifier keys put into a surface, as the app puts a seat's or the machine's: a part that hears the
// Command key hears it held and let go.
@Suite("SurfaceModifiers")
@MainActor
struct SurfaceModifiersTests {
    // MARK: - Test
    @Test("a quick pick hears Command held and let go as the surface's modifiers change")
    func commandKey() throws {
        // Given
        let list = PickList()
        list.items = ["Finder", "Notes"]
        let source = try Self.source(AnyView(PickListView(list: list)))
        defer { source.end() }

        // When
        _ = source.input(Self.flags(["meta"]))
        _ = source.input(Self.flags(["meta", "shift"]))
        let held = list.commandKey
        _ = source.input(Self.flags([]))

        // Then
        #expect(held == [true], "Command held is heard once, Shift with it no change")
        #expect(list.commandKey == [true, false], "Command let go is heard")
    }

    // MARK: - Private
    // A surface 200 by 100 drawing `root`, laid out.
    private static func source(_ root: AnyView) throws -> SurfaceSource {
        let source = SurfaceSource(
            id: 1,
            content: .view(root),
            carrier: FrameRecorder(width: 200, height: 100),
            sealed: { _, _ in }
        )
        try source.sized(width: 200, height: 100, scale: 1)
        wait(0.3, ticking: source)
        return source
    }

    private static func flags(_ modifiers: [String]) -> [JSONName: JSONValue] {
        ["type": .string("flagsChanged"), "modifiers": .array(modifiers.map(JSONValue.string))]
    }

    // Runs the main run loop for `seconds`, `source` ticked each sixtieth of a second.
    private static func wait(_ seconds: Double, ticking source: SurfaceSource) {
        let end = Date(timeIntervalSinceNow: seconds)
        var next = Date()
        while Date() < end {
            RunLoop.main.run(mode: .default, before: min(next, end))
            guard Date() >= next else { continue }
            source.tick()
            next = Date(timeIntervalSinceNow: 1.0 / 60)
        }
    }
}
