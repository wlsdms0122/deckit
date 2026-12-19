//
//  SelectWheelTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// A select's long list, presented over a page that scrolls as a select presents it, is moved by the wheel turned over
// it, as a seat turns it: the list scrolls past the rows it showed, and the page under it stays.
@Suite("Select wheel")
@MainActor
struct SelectWheelTests {
    // MARK: - Public
    @Test("a turn over an open long list scrolls the list, not the page under it")
    func turnScrollsList() throws {
        // Given
        let items = (1...30).map { index in MenuItem("Family \(index)", isChecked: index == 1) {} }
        let source = SurfaceSource(
            id: 1,
            content: .view(AnyView(SelectWheelPage(items: items))),
            carrier: FrameRecorder(width: 300, height: 480),
            sealed: { _, _ in }
        )
        defer { source.end() }
        try source.sized(width: 300, height: 480, scale: 1)
        Self.wait(0.3, ticking: source)
        let select = try Self.place("combobox", "Font", in: source)
        let first = try Self.options(source)
        let list = try Self.place("listbox", "Font", in: source)

        // When
        _ = source.input(Self.turn(at: CGPoint(x: list.midX, y: list.midY), dy: 240))
        Self.wait(0.3, ticking: source)

        // Then
        let turned = try Self.options(source)
        #expect(first.first == "Family 1", "the list opens at its first row")
        #expect(!turned.contains("Family 1"), "the first row is scrolled away")
        #expect(turned.contains("Family 15"), "rows past those shown at first are shown")
        #expect(try Self.place("combobox", "Font", in: source) == select, "the page under the list stays")
    }

    @Test(
        "turns over an open list of hundreds of rows read every row, on a page alone or in contents",
        arguments: [false, true]
    )
    func turnsReadEveryRow(isContents: Bool) throws {
        // Given
        let items = (1...260).map { index in MenuItem("Family \(index)", isChecked: index == 40) {} }
        let source = SurfaceSource(
            id: 1,
            content: .view(AnyView(SelectWheelPage(items: items, isContents: isContents))),
            carrier: FrameRecorder(width: 600, height: 480),
            sealed: { _, _ in }
        )
        defer { source.end() }
        try source.sized(width: 600, height: 480, scale: 1)
        Self.wait(0.3, ticking: source)
        let rows = { try Self.options(source).filter { $0.hasPrefix("Family ") } }
        var read = Set(try rows())
        let list = try Self.place("listbox", "Font", in: source)

        // When
        for _ in 0..<120 {
            _ = source.input(Self.turn(at: CGPoint(x: list.midX, y: list.midY), dy: 240))
            Self.wait(0.1, ticking: source)
            let before = read.count
            read.formUnion(try rows())
            guard read.count > before else { break }
        }

        // Then
        #expect(read.count == 260, "rows read: \(read.count)")
    }

    // MARK: - Private
    private static func turn(at point: CGPoint, dy: Double) -> [JSONName: JSONValue] {
        [
            "type": .string("scroll"),
            "x": .number(point.x),
            "y": .number(point.y),
            "deltaX": .number(0),
            "deltaY": .number(dy)
        ]
    }

    // The names of the options read now.
    private static func options(_ source: SurfaceSource) throws -> [String] {
        try lines(source).compactMap { line in
            guard
                case let .object(members) = line,
                members["role"] == .string("option"),
                case let .string(name)? = members["name"]
            else { return nil }
            return name
        }
    }

    // Where the part read as `role` named `name` lies, in the surface's points from its top left.
    private static func place(_ role: String, _ name: String, in source: SurfaceSource) throws -> CGRect {
        let reading = try #require(source.reading)
        let line = try #require(
            try lines(source).first { line in
                guard case let .object(members) = line else { return false }
                return members["role"] == .string(role) && members["name"] == .string(name)
            }
        )
        guard case let .object(members) = line, case let .number(number)? = members["number"] else { return .zero }
        let answer = reading.answer("place(\"\(reading.key)\", \(Int(number)))")
        guard
            case let .object(placed)? = answer,
            case let .object(rect)? = placed["rect"],
            case let .number(x)? = rect["x"],
            case let .number(y)? = rect["y"],
            case let .number(width)? = rect["width"],
            case let .number(height)? = rect["height"]
        else { return .zero }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    private static func lines(_ source: SurfaceSource) throws -> [JSONValue] {
        let reading = try #require(source.reading)
        guard
            case let .object(top)? = reading.answer("outline({})"),
            case let .array(lines)? = top["lines"]
        else { return [] }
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
