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
        let button = ReadPart(number: 1, role: "button", name: "Press", states: [], frame: left, parent: nil)
        let field = ReadPart(number: 2, role: "textbox", name: "Text", states: [], frame: right, parent: nil)
        reading.update([button, field])
        reading.frame()
        _ = reading.answer("outline({})")
        reading.update([button, field])
        reading.frame()
        let pressed = ReadPart(number: 1, role: "button", name: "Pressed", states: [], frame: left, parent: nil)
        let toggle = ReadPart(number: 3, role: "checkbox", name: "On", states: [], frame: right, parent: nil)
        reading.update([pressed, toggle])
        reading.update([pressed, toggle])
        reading.frame()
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

    @Test("a part a frame settled takes its number in reading order as a call first reads it")
    func numbersAsACallReads() throws {
        let reading = SurfaceReading(size: { CGSize(width: 300, height: 100) }) { _, _ in }
        let left = CGRect(x: 0, y: 0, width: 8, height: 8)
        let right = CGRect(x: 9, y: 0, width: 8, height: 8)
        let alpha = ReadPart(number: 1, role: "button", name: "Alpha", states: [], frame: right, parent: nil)
        let beta = ReadPart(number: 2, role: "button", name: "Beta", states: [], frame: left, parent: nil)
        let gamma = ReadPart(number: 3, role: "button", name: "Gamma", states: [], frame: left, parent: nil)
        reading.update([alpha])
        reading.frame()
        reading.update([beta, alpha])
        reading.frame()
        let first = try #require(Self.items(Self.member(reading.answer("outline({})"), "lines")))
        reading.update([gamma, beta, alpha])
        reading.frame()
        let then = try #require(Self.items(Self.member(reading.answer("outline({})"), "lines")))

        #expect(first.map { Self.member($0, "name") } == ["Beta", "Alpha"].map(JSONValue.string))
        #expect(first.map { Self.member($0, "number") } == [1, 2].map(JSONValue.number))
        #expect(then.map { Self.member($0, "name") } == ["Gamma", "Beta", "Alpha"].map(JSONValue.string))
        #expect(then.map { Self.member($0, "number") } == [3, 1, 2].map(JSONValue.number))
    }

    @Test("a toolbar's two buttons read under it, and a field with the focus as focused with what it selects")
    func readsHeldPartsAndFocus() throws {
        let window = SurfaceWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 300, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let reading = SurfaceReading(size: { [window] in window.contentView?.bounds.size ?? .zero }) { _, _ in }
        let root = VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Color.white
                    .frame(width: 40, height: 20)
                    .read(role: "button", name: "Back")
                Color.white
                    .frame(width: 40, height: 20)
                    .read(role: "button", name: "Next")
            }
            .read(role: "toolbar", name: "Tools")
            TextField("Text", text: .constant("hello"))
                .frame(width: 160)
                .read(role: "textbox", name: "Text", value: "hello")
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .coordinateSpace(.named(SurfaceReading.space))
        .onPreferenceChange(ReadParts.self) { parts in
            MainActor.assumeIsolated { reading.update(parts) }
        }
        let hosting = NSHostingView(rootView: root)
        window.contentView = hosting
        reading.view = hosting
        hosting.layoutSubtreeIfNeeded()
        defer { window.close() }
        let outline = try #require(reading.answer("outline({})"))
        let lines = try #require(Self.items(Self.member(outline, "lines")))
        #expect(lines.map { Self.member($0, "name") } == ["Tools", "Back", "Next", "Text"].map(JSONValue.string))
        #expect(lines.map { Self.member($0, "depth") } == [0, 1, 1, 0].map(JSONValue.number))
        let key = try #require(Self.member(outline, "key"))
        let tools = try #require(Self.member(lines.first, "number"))
        let node = reading.answer("node(\(Self.text(key)), \(Self.text(tools)), {})")
        let held = try #require(Self.items(Self.member(node, "lines")))
        #expect(held.map { Self.member($0, "name") } == ["Back", "Next"].map(JSONValue.string))
        #expect(held.map { Self.member($0, "depth") } == [1, 1].map(JSONValue.number))
        let control = try #require(Self.field(in: hosting))
        #expect(window.makeFirstResponder(control))
        let editor = try #require(window.firstResponder as? NSTextView)
        editor.setSelectedRange(NSRange(location: 1, length: 3))
        let field = try #require(Self.member(lines.last, "number"))
        let read = try #require(reading.answer("node(\(Self.text(key)), \(Self.text(field)), {})"))
        let states = Self.member(Self.member(read, "line"), "states")
        #expect(states == .array([.string("focused"), .string("value \"hello\"")]))
        #expect(Self.member(read, "selection") == .object(["start": .number(1), "end": .number(4)]))
        #expect(Self.member(read, "caret") != nil)
        #expect(Self.items(Self.member(read, "selected"))?.count == 1)
    }

    @Test("an open menu reads as a menu of its items, placed under its anchor past the row that clips the anchor")
    func readsOpenMenu() throws {
        let window = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 300, height: 200),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let reading = SurfaceReading(size: { [window] in window.contentView?.bounds.size ?? .zero }) { _, _ in }
        let menu = MenuList(name: "Menu", items: [MenuItem("Alpha") {}, MenuItem("Beta") {}]) { _ in }
        let root = HStack {
            Color.white
                .frame(width: 80, height: 30)
                .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                    [Presentation(id: UUID(), anchor: anchor, content: AnyView(menu), close: {})]
                }
        }
        .frame(height: 30)
        .clipped()
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(PresentationLayer(open: OpenPresentations()))
        .coordinateSpace(.named(SurfaceReading.space))
        .onPreferenceChange(ReadParts.self) { parts in
            MainActor.assumeIsolated { reading.update(parts) }
        }
        window.contentView = NSHostingView(rootView: root)
        window.contentView?.layoutSubtreeIfNeeded()
        defer { window.close() }

        let outline = try #require(reading.answer("outline({})"))
        let lines = try #require(Self.items(Self.member(outline, "lines")))
        #expect(lines.map { Self.member($0, "role") } == ["menu", "menuitem", "menuitem"].map { .string($0) })
        #expect(lines.map { Self.member($0, "name") } == ["Menu", "Alpha", "Beta"].map { .string($0) })
        #expect(Self.member(lines.last, "depth") == .number(1))
        let key = try #require(Self.member(outline, "key"))
        let item = try #require(Self.member(lines[1], "number"))
        let place = reading.answer("place(\(Self.text(key)), \(Self.text(item)))")
        guard case let .number(top)? = Self.member(Self.member(place, "rect"), "y") else {
            Issue.record("no rect: \(String(describing: place))")
            return
        }
        #expect(top >= 44)
    }

    @Test("a button row reads its words as text lines under it, with no ref and no state")
    func readsRowText() throws {
        let surface = HostedSurface(
            VStack(spacing: 0) {
                DeckitRow("Ada Lovelace")
                    .read(role: "button", name: "Ada Lovelace", states: ["not pressed"])
                DeckitRow {
                    DeckitText("Bob Hope")
                    DeckitText("following")
                }
                .read(role: "button", name: "Bob Hope, following", states: ["pressed"])
            }
        )
        let window = surface.window
        let hosting = surface.hosting
        let reading = surface.reading
        hosting.layoutSubtreeIfNeeded()
        defer { window.close() }
        let outline = try #require(reading.answer("outline({})"))
        let lines = try #require(Self.items(Self.member(outline, "lines")))
        let names = ["Ada Lovelace", "Ada Lovelace", "Bob Hope, following", "Bob Hope", "following"]
        #expect(lines.map { Self.member($0, "name") } == names.map(JSONValue.string))
        let roles = ["button", "text", "button", "text", "text"]
        #expect(lines.map { Self.member($0, "role") } == roles.map(JSONValue.string))
        #expect(lines.map { Self.member($0, "depth") } == [0, 1, 0, 1, 1].map(JSONValue.number))
        #expect(lines.map { Self.member($0, "number") == nil } == [false, true, false, true, true])
        #expect(lines.map { Self.member($0, "states") == nil } == [false, true, false, true, true])
    }

    @Test("selectable text reads as text a person can select, and other text with no state")
    func readsSelectableText() throws {
        let surface = HostedSurface(
            VStack(spacing: 0) {
                DeckitText("Plain")
                DeckitSelectableText("It failed to start.")
            }
        )
        let window = surface.window
        let hosting = surface.hosting
        let reading = surface.reading
        hosting.layoutSubtreeIfNeeded()
        defer { window.close() }
        let outline = try #require(reading.answer("outline({})"))
        let lines = try #require(Self.items(Self.member(outline, "lines")))
        #expect(lines.map { Self.member($0, "name") } == ["Plain", "It failed to start."].map(JSONValue.string))
        #expect(lines.map { Self.member($0, "role") } == ["text", "text"].map(JSONValue.string))
        #expect(lines.map { Self.member($0, "states") } == [nil, .array([.string("selectable")])])
        #expect(lines.allSatisfy { Self.member($0, "number") == nil })
    }

    @Test("a part its content laid as the read came is read, numbered in reading order")
    func readsWhatWasLaidAsItCame() throws {
        let board = NamesBoard(["Alpha"])
        let surface = HostedSurface(NamesRow(board: board))
        let window = surface.window
        let reading = surface.reading
        surface.hosting.layoutSubtreeIfNeeded()
        defer { window.close() }
        board.names = ["Beta", "Alpha"]
        let outline = try #require(reading.answer("outline({})"))
        let lines = try #require(Self.items(Self.member(outline, "lines")))
        #expect(lines.map { Self.member($0, "name") } == ["Bar", "Beta", "Alpha"].map(JSONValue.string))
        #expect(lines.map { Self.member($0, "number") } == [1, 2, 3].map(JSONValue.number))
    }

    @Test("a pressed row holds the focus and reads focused, and Return presses it again")
    func readsPressedRowFocus() throws {
        var presses = 0
        let surface = HostedSurface(
            DeckitRow("Ada Lovelace")
                .read(role: "button", name: "Ada Lovelace", states: ["not pressed"])
                .press { presses += 1 }
        )
        let window = surface.window
        let hosting = surface.hosting
        let reading = surface.reading
        hosting.layoutSubtreeIfNeeded()
        defer { window.close() }
        let row = try #require(Self.items(Self.member(reading.answer("outline({})"), "lines"))?.first)
        #expect(Self.member(row, "states") == .array([.string("not pressed")]))
        window.orderFrontRegardless()
        window.makeKey()
        let middle = CGPoint(x: 140, y: hosting.bounds.height - 10)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(
                NSEvent.mouseEvent(
                    with: type,
                    location: middle,
                    modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber,
                    context: nil,
                    eventNumber: 0,
                    clickCount: 1,
                    pressure: 1
                )
            )
            window.sendEvent(event)
        }
        Self.settle(hosting)
        #expect(presses == 1)
        let pressed = try #require(Self.items(Self.member(reading.answer("outline({})"), "lines"))?.first)
        #expect(Self.member(pressed, "states") == .array([.string("not pressed"), .string("focused")]))
        let key = try #require(
            NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: "\r",
                charactersIgnoringModifiers: "\r",
                isARepeat: false,
                keyCode: 36
            )
        )
        window.sendEvent(key)
        Self.settle(hosting)
        #expect(presses == 2)
    }

    // MARK: - Private
    // The events sent so far handled and `view` laid out again.
    private static func settle(_ view: NSView) {
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        view.layoutSubtreeIfNeeded()
    }

    // The first text field in `view` or under it.
    private static func field(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField { return field }
        return view.subviews.lazy.compactMap { field(in: $0) }.first
    }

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
