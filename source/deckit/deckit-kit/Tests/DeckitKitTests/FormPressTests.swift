//
//  FormPressTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
import DeckitWire
@testable import DeckitKit

// The form parts pressed and keyed as a seat presses and keys them, in a window ordered in away from every screen and
// never made key: each part pressed where the seat reads it.
@Suite("Form press")
@MainActor
struct FormPressTests {
    // MARK: - Public
    @Test("a select opened reads its choices as ui.select's do, a listbox of options, the chosen one selected")
    func selectOpensListbox() throws {
        let choices = [PartChoice("small", label: "Small"), PartChoice("large", label: "Large")]
        let surface = Self.hosted(DeckitSelect(selection: .constant("large"), label: "Size", choices: choices))
        defer { surface.window.close() }

        try Self.press("combobox", "Size", in: surface)

        let read = Self.lines(surface).map { [Self.member($0, "role"), Self.member($0, "name")] }
        #expect(read.contains([.string("listbox"), .string("Size")]))
        #expect(read.contains([.string("option"), .string("Small")]))
        #expect(!read.contains { $0.first == .string("menuitem") || $0.first == .string("menu") })
        let selected = Self.lines(surface).filter { Self.member($0, "states") == .array([.string("selected")]) }
        #expect(selected.map { Self.member($0, "name") } == [.string("Large")])
    }

    @Test("a toggle pressed flips and tells its change; a disabled one does not")
    func togglePressed() throws {
        var told: [Bool] = []
        var isOn = false
        let binding = Binding(get: { isOn }) { turned in
            isOn = turned
            told.append(turned)
        }
        let surface = Self.hosted(
            VStack(alignment: .leading) {
                DeckitToggle(isOn: binding, label: "Sync")
                DeckitToggle(isOn: binding, label: "Locked", isEnabled: false)
            }
        )
        defer { surface.window.close() }

        try Self.press("switch", "Sync", in: surface)
        try Self.press("switch", "Sync", in: surface)
        try Self.press("switch", "Locked", in: surface)

        #expect(told == [true, false])
    }

    @Test("a segment pressed is chosen and read checked")
    func segmentPressed() throws {
        var width = "small"
        let choices = [PartChoice("small", label: "Small"), PartChoice("large", label: "Large")]
        let surface = Self.hosted(
            DeckitSegmented(
                selection: Binding(get: { width }, set: { width = $0 }),
                label: "Width",
                choices: choices
            )
        )
        defer { surface.window.close() }

        try Self.press("radio", "Large", in: surface)

        #expect(width == "large")
    }

    @Test("a stepper's buttons step within its range")
    func stepperSteps() throws {
        var size = 23.0
        let surface = Self.hosted(
            DeckitStepper(value: Binding(get: { size }, set: { size = $0 }), label: "Text size", range: 9...24)
        )
        defer { surface.window.close() }
        let field = try Self.place("spinbutton", "Text size", in: surface)

        Self.press(at: CGPoint(x: field.maxX + 8, y: field.midY), in: surface)
        Self.press(at: CGPoint(x: field.maxX + 8, y: field.midY), in: surface)
        #expect(size == 24)

        Self.press(at: CGPoint(x: field.minX - 8, y: field.midY), in: surface)
        #expect(size == 23)
    }

    @Test("Up and Down in a stepper's field step it within its range")
    func stepperKeysStep() throws {
        var size = 22.0
        let surface = Self.hosted(
            DeckitStepper(value: Binding(get: { size }, set: { size = $0 }), label: "Text size", range: 9...24)
        )
        defer { surface.window.close() }
        let field = try #require(Self.textField(in: surface.hosting))
        surface.window.makeFirstResponder(field)

        Self.key(126, "\u{F700}", in: surface)
        #expect(size == 23)
        Self.key(126, "\u{F700}", in: surface)
        Self.key(126, "\u{F700}", in: surface)
        #expect(size == 24)
        Self.key(125, "\u{F701}", in: surface)
        #expect(size == 23)
    }

    @Test("a key cell records a chord, Escape stops it untold, Delete clears, the next recording ends it")
    func keyCellRecords() throws {
        let keys = ShellKeys(nil)
        var told: [Keystroke?] = []
        let surface = Self.hosted(
            VStack(alignment: .leading) {
                DeckitKeyRecorder("Open", keystroke: nil, keys: keys) { told.append($0) }
                DeckitKeyRecorder("Close", keystroke: nil, keys: keys) { told.append($0) }
            }
        )
        defer { surface.window.close() }
        let heard = { (id: Int, code: String, meta: Bool) in
            keys.heard(
                Channels.ShellKey.recorded.name,
                .object([
                    "id": .number(Double(id)),
                    "keystroke": .object(["code": .string(code), "meta": .bool(meta)])
                ])
            )
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }

        try Self.press("button", "Open", in: surface)
        heard(1, "MetaLeft", true)
        #expect(try Self.states("button", "Open", in: surface).contains(.string("pressed")))
        heard(1, "KeyK", true)
        try Self.press("button", "Open", in: surface)
        heard(2, "Escape", false)
        try Self.press("button", "Open", in: surface)
        heard(3, "Backspace", false)
        try Self.press("button", "Open", in: surface)
        try Self.press("button", "Close", in: surface)

        #expect(told == [Keystroke(code: "KeyK", meta: true), nil])
        #expect(try Self.states("button", "Open", in: surface).contains(.string("not pressed")))
        #expect(try Self.states("button", "Close", in: surface).contains(.string("pressed")))
    }

    @Test("a table of contents reads as a listbox of sections; an option pressed goes to its section, takes the keys")
    func contentsGoes() throws {
        var current = "general"
        let sections = ["General", "Keyboard", "Mods", "About"].map { title in
            ContentsSection(id: title.lowercased(), title: title, glyph: "gear")
        }
        let surface = Self.hosted(
            DeckitContents(
                sections: sections,
                current: Binding(get: { current }, set: { current = $0 }),
                sidebarWidth: 100
            ) { section in
                Text(section.title)
                    .frame(height: 150, alignment: .top)
            }
            .frame(height: 160)
        )

        let read = Self.lines(surface).map { [Self.member($0, "role"), Self.member($0, "name")] }
        #expect(read.contains([.string("navigation"), .string("Sections")]))
        #expect(read.contains { $0.first == .string("listbox") })
        #expect(!read.contains { $0.first == .string("tree") || $0.first == .string("treeitem") })
        #expect(read.filter { $0.first == .string("option") }.count == 4)
        #expect(try Self.states("option", "General", in: surface).contains(.string("selected")))
        try Self.press("option", "Mods", in: surface)
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        surface.hosting.layoutSubtreeIfNeeded()

        #expect(current == "mods")
        #expect(try Self.states("option", "Mods", in: surface).contains(.string("selected")))
        #expect(try !Self.states("option", "General", in: surface).contains(.string("selected")))
        Self.key(125, "\u{F701}", in: surface)
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))

        #expect(current == "about")
    }

    @Test("an option pressed in a window on no screen scrolls its section to the top at once")
    func contentsScrolls() throws {
        var current = "general"
        let sections = ["General", "Keyboard", "Mods", "About"].map { title in
            ContentsSection(id: title.lowercased(), title: title, glyph: "gear")
        }
        let surface = Self.hosted(
            DeckitContents(
                sections: sections,
                current: Binding(get: { current }, set: { current = $0 }),
                sidebarWidth: 100
            ) { section in
                Color.clear
                    .frame(height: 150)
                    .read(role: "group", name: section.title)
            }
            .frame(height: 160)
        )
        let groups = { Self.lines(surface).filter { Self.member($0, "role") == .string("group") } }
        #expect(groups().map { Self.member($0, "name") }.contains(.string("General")))

        try Self.press("option", "Mods", in: surface)
        RunLoop.main.run(until: Date().addingTimeInterval(1.8))
        surface.hosting.layoutSubtreeIfNeeded()

        #expect(current == "mods")
        let names = groups().map { Self.member($0, "name") }
        #expect(names.first == .string("Mods"))
        #expect(!names.contains(.string("General")))
    }

    @Test("the list's arrows move by one within its items, Home and End to its ends")
    func contentsKeysMove() {
        typealias Contents = DeckitContents<EmptyView>
        #expect(Contents.moved(.downArrow, from: 0, count: 4) == 1)
        #expect(Contents.moved(.downArrow, from: 3, count: 4) == 3)
        #expect(Contents.moved(.upArrow, from: 0, count: 4) == 0)
        #expect(Contents.moved(.end, from: 1, count: 4) == 3)
        #expect(Contents.moved(.home, from: 2, count: 4) == 0)
        #expect(Contents.moved(.space, from: 2, count: 4) == nil)
    }

    // MARK: - Private
    private static func hosted(_ root: some View) -> HostedSurface {
        let surface = HostedSurface(
            root
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(20)
                .modifier(PresentationLayer(open: OpenPresentations()))
        )
        surface.window.setContentSize(CGSize(width: 280, height: 200))
        surface.window.orderFrontRegardless()
        surface.hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        return surface
    }

    // The part read as `role` named `name` pressed at its middle.
    private static func press(_ role: String, _ name: String, in surface: HostedSurface) throws {
        let rect = try place(role, name, in: surface)
        press(at: CGPoint(x: rect.midX, y: rect.midY), in: surface)
    }

    // Where the part read as `role` named `name` lies, in the surface's points from its top left.
    private static func place(_ role: String, _ name: String, in surface: HostedSurface) throws -> CGRect {
        guard case let .number(number)? = member(try line(role, name, in: surface), "number") else { return .zero }
        let answer = surface.reading.answer("place(\"\(surface.reading.key)\", \(Int(number)))")
        guard case let .object(rect)? = member(answer, "rect"),
              case let .number(x)? = rect["x"], case let .number(y)? = rect["y"],
              case let .number(width)? = rect["width"], case let .number(height)? = rect["height"]
        else { return .zero }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    private static func states(_ role: String, _ name: String, in surface: HostedSurface) throws -> [JSONValue] {
        guard case let .array(states)? = member(try line(role, name, in: surface), "states") else { return [] }
        return states
    }

    private static func line(_ role: String, _ name: String, in surface: HostedSurface) throws -> JSONValue {
        try #require(
            lines(surface).first { member($0, "role") == .string(role) && member($0, "name") == .string(name) }
        )
    }

    private static func press(at point: CGPoint, in surface: HostedSurface) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(
                with: type,
                location: CGPoint(x: point.x, y: surface.hosting.bounds.height - point.y),
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: surface.window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            ) else { continue }
            surface.window.sendEvent(event)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        surface.hosting.layoutSubtreeIfNeeded()
    }

    // The first text field in `view` and its subviews.
    private static func textField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap { textField(in: $0) }.first
    }

    // The key `code` typing `characters` pressed and let go in the surface's window, to its first responder.
    private static func key(_ code: UInt16, _ characters: String, in surface: HostedSurface) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: [.numericPad, .function],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: surface.window.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: false,
                keyCode: code
            ) else { continue }
            surface.window.sendEvent(event)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        surface.hosting.layoutSubtreeIfNeeded()
    }

    private static func lines(_ surface: HostedSurface) -> [JSONValue] {
        guard case let .object(outline)? = surface.reading.answer("outline({})"),
              case let .array(lines)? = outline["lines"]
        else { return [] }
        return lines
    }

    private static func member(_ value: JSONValue?, _ name: JSONName) -> JSONValue? {
        guard case let .object(members)? = value else { return nil }
        return members[name]
    }
}
