//
//  SurfaceWheelTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// A turn of the wheel put into a surface, as the app puts the machine's or a seat's: the part that takes it there
// hears it, else the scroll view there scrolls.
@Suite("SurfaceWheel")
@MainActor
struct SurfaceWheelTests {
    // MARK: - Test
    @Test("a turn goes to the smallest part that takes the wheel under it")
    func parts() throws {
        // Given
        let probe = WheelProbe()
        let source = try Self.source(AnyView(WheelBoard(probe: probe)))
        defer { source.end() }

        // When
        _ = source.input(Self.turn(at: CGPoint(x: 30, y: 30), dx: 0, dy: 50))
        _ = source.input(Self.turn(at: CGPoint(x: 150, y: 80), dx: 12, dy: 0))

        // Then
        #expect(probe.inner == CGVector(dx: 0, dy: 50), "the inner part takes a turn over it")
        #expect(probe.outer == CGVector(dx: 12, dy: 0), "the outer part takes a turn over it alone")
    }

    @Test("a turn over a scroll view scrolls it, down for a turn down")
    func scrolls() throws {
        // Given
        let probe = WheelProbe()
        let source = try Self.source(AnyView(ScrollBoard(probe: probe)))
        defer { source.end() }
        let before = probe.top

        // When
        _ = source.input(Self.turn(at: CGPoint(x: 100, y: 50), dx: 0, dy: 50))
        Self.wait(0.3, ticking: source)

        // Then
        #expect(before == 0, "the content starts at the top")
        #expect(probe.top == -50, "the content is 50 up once turned down by 50")
    }

    @Test("a turn down over a part that scrolls sideways alone scrolls the scroll view holding it")
    func passesOnFromSideways() throws {
        // Given
        let probe = WheelProbe()
        let source = try Self.source(AnyView(NestedScrollBoard(probe: probe)))
        defer { source.end() }

        // When
        _ = source.input(Self.turn(at: CGPoint(x: 100, y: 20), dx: 0, dy: 30))
        Self.wait(0.3, ticking: source)

        // Then
        #expect(probe.top == -30, "the content is 30 up once turned down by 30 over the sideways scroller")
    }

    @Test("a turn down over words a person can select scrolls the scroll view holding them")
    func passesOnFromWords() throws {
        // Given
        let probe = WheelProbe()
        let source = try Self.source(AnyView(NestedScrollBoard(probe: probe)))
        defer { source.end() }

        // When
        _ = source.input(Self.turn(at: CGPoint(x: 100, y: 60), dx: 0, dy: 30))
        Self.wait(0.3, ticking: source)

        // Then
        #expect(probe.top == -30, "the content is 30 up once turned down by 30 over the words")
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

    private static func turn(at point: CGPoint, dx: Double, dy: Double) -> [JSONName: JSONValue] {
        [
            "type": .string("scroll"),
            "x": .number(point.x),
            "y": .number(point.y),
            "deltaX": .number(dx),
            "deltaY": .number(dy)
        ]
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
