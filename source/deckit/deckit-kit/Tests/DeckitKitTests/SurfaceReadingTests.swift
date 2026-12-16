//
//  SurfaceReadingTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// The reading of a surface's content: the parts its views mark, read as a page's reader reads.
@Suite("SurfaceReading")
@MainActor
struct SurfaceReadingTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    @Test("a view's two marked parts read as lines, each placed at its frame")
    func readsMarkedParts() throws {
        let window = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 300, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let reading = SurfaceReading(size: { [window] in window.contentView?.bounds.size ?? .zero }) { _, _ in }
        let root = HStack(spacing: 10) {
            Color.white
                .frame(width: 80, height: 30)
                .read(role: "button", name: "Press")
            Color.white
                .frame(width: 160, height: 30)
                .read(role: "textbox", name: "Text", value: "hi")
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .coordinateSpace(.named(SurfaceReading.space))
        .onPreferenceChange(ReadParts.self) { parts in
            MainActor.assumeIsolated { reading.update(parts) }
        }
        window.contentView = NSHostingView(rootView: root)
        window.contentView?.layoutSubtreeIfNeeded()
        defer { window.close() }

        let outline = try #require(reading.answer("outline({})"))
        let lines = try #require(Self.items(Self.member(outline, "lines")))
        #expect(lines.count == 2)
        #expect(Self.member(lines.first, "role") == .string("button"))
        #expect(Self.member(lines.first, "name") == .string("Press"))
        #expect(Self.member(lines.last, "role") == .string("textbox"))
        #expect(Self.member(lines.last, "states") == .array([.string("value \"hi\"")]))
        let key = try #require(Self.member(outline, "key"))
        let button = try #require(Self.member(lines.first, "number"))
        let field = try #require(Self.member(lines.last, "number"))
        let place = reading.answer("place(\(Self.text(key)), \(Self.text(button)))")
        #expect(Self.member(place, "rect") == Self.rect(x: 10, y: 10, width: 80, height: 30))
        let placed = reading.answer("place(\(Self.text(key)), \(Self.text(field)))")
        #expect(Self.member(placed, "rect") == Self.rect(x: 100, y: 10, width: 160, height: 30))
    }

    @Test("a part changed, added and gone each read since a count, and each change sealed")
    func readsChanges() throws {
        var sealed: [Int] = []
        let reading = SurfaceReading(size: { CGSize(width: 300, height: 100) }) { _, count in sealed.append(count) }
        let left = CGRect(x: 0, y: 0, width: 8, height: 8)
        let right = CGRect(x: 9, y: 0, width: 8, height: 8)
        let button = ReadPart(number: 1, role: "button", name: "Press", states: [], frame: left)
        let field = ReadPart(number: 2, role: "textbox", name: "Text", states: [], frame: right)
        reading.update([button, field])
        reading.update([button, field])
        let pressed = ReadPart(number: 1, role: "button", name: "Pressed", states: [], frame: button.frame)
        let toggle = ReadPart(number: 3, role: "checkbox", name: "On", states: [], frame: field.frame)
        reading.update([pressed, toggle])
        let key = Self.text(.string(reading.key))

        let changes = try #require(reading.answer("changes(\(key), 1)"))
        #expect(sealed == [1, 2])
        #expect(Self.member(changes, "from") == .number(1))
        #expect(Self.member(changes, "count") == .number(2))
        let entries = try #require(Self.items(Self.member(changes, "entries")))
        #expect(entries.map { Self.member($0, "kind") } == [.string("~"), .string("-"), .string("+")])
        #expect(Self.member(entries.first, "name") == .string("Pressed"))
        #expect(Self.member(entries[1], "number") == .number(2))
        #expect(Self.member(reading.answer("changes(\(key), 3)"), "error") == .string("STALE"))
        #expect(Self.member(reading.answer("node(\(key), 2, {})"), "error") == .string("GONE"))
    }

    // MARK: - Private
    private static func member(_ value: JSONValue?, _ name: JSONName) -> JSONValue? {
        guard case let .object(members)? = value else { return nil }
        return members[name]
    }

    private static func items(_ value: JSONValue?) -> [JSONValue]? {
        guard case let .array(items)? = value else { return nil }
        return items
    }

    private static func text(_ value: JSONValue) -> String {
        String(decoding: (try? JSONWriter().write(value)) ?? Data("null".utf8), as: UTF8.self)
    }

    private static func rect(x: Double, y: Double, width: Double, height: Double) -> JSONValue {
        .object(["x": .number(x), "y": .number(y), "width": .number(width), "height": .number(height)])
    }
}
