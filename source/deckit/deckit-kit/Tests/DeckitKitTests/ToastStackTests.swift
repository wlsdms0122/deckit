//
//  ToastStackTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// Toasts are laid as `ui.toast` lays them: stacked at the page's bottom right, 12 from its edges and 8 apart, the
// newest nearest the edge, four at most.
@Suite("Toast stack")
@MainActor
struct ToastStackTests {
    // MARK: - Public
    @Test("toasts stack at the bottom right, 12 from the edges, the newest nearest it, four at most")
    func stackAtBottomRight() throws {
        // Given
        var stack = ToastStack()
        for index in 1...5 {
            stack.tell("Toast \(index)", kind: .failure)
        }
        let page = Color.clear.overlay { DeckitToasts(stack: .constant(stack)) }
        let source = SurfaceSource(
            id: 1,
            content: .view(AnyView(page)),
            carrier: FrameRecorder(width: 400, height: 300),
            sealed: { _, _ in }
        )
        defer { source.end() }

        // When
        try source.sized(width: 400, height: 300, scale: 1)
        Self.wait(0.3, ticking: source)

        // Then
        let lines = try Self.lines(source)
        let texts = lines.compactMap { Self.member($0, "role") == .string("text") ? Self.member($0, "name") : nil }
        #expect(texts == ["Toast 2", "Toast 3", "Toast 4", "Toast 5"].map(JSONValue.string))
        let alerts = try lines.filter { Self.member($0, "role") == .string("alert") }.map { try Self.place($0, source) }
        #expect(alerts.count == 4)
        let newest = try #require(alerts.last)
        #expect(abs(newest.maxX - (400 - 12)) < 0.5, "newest: \(newest)")
        #expect(abs(newest.maxY - (300 - 12)) < 0.5, "newest: \(newest)")
        for (upper, lower) in zip(alerts, alerts.dropFirst()) {
            #expect(abs(lower.minY - upper.maxY - 8) < 0.5, "\(upper) over \(lower)")
            #expect(abs(lower.maxX - upper.maxX) < 0.5)
        }
    }

    @Test("a toast closed leaves the others, and one more than four closes the oldest")
    func closeAndMost() {
        // Given
        var stack = ToastStack()
        for index in 1...4 {
            stack.tell("Toast \(index)")
        }

        // When
        stack.close(stack.notes[1].id)
        stack.tell("Toast 5")
        stack.tell("Toast 6")

        // Then
        #expect(stack.notes.map(\.text) == ["Toast 3", "Toast 4", "Toast 5", "Toast 6"])
    }

    // MARK: - Private
    private static func member(_ value: JSONValue, _ name: JSONName) -> JSONValue? {
        guard case let .object(members) = value else { return nil }
        return members[name]
    }

    // Where the part read as `line` lies, in the surface's points from its top left.
    private static func place(_ line: JSONValue, _ source: SurfaceSource) throws -> CGRect {
        let reading = try #require(source.reading)
        guard case let .number(number)? = member(line, "number") else { return .zero }
        let answer = reading.answer("place(\"\(reading.key)\", \(Int(number)))")
        guard
            let rect = answer.flatMap({ member($0, "rect") }),
            case let .number(x)? = member(rect, "x"),
            case let .number(y)? = member(rect, "y"),
            case let .number(width)? = member(rect, "width"),
            case let .number(height)? = member(rect, "height")
        else { return .zero }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    private static func lines(_ source: SurfaceSource) throws -> [JSONValue] {
        let reading = try #require(source.reading)
        guard case let .array(lines)? = reading.answer("outline({})").flatMap({ member($0, "lines") }) else {
            return []
        }
        return lines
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
