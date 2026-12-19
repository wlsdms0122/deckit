//
//  FormPartTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// The form parts Settings uses, each read by a seat as its web part reads: role, name and states with the value.
@Suite("Form part")
@MainActor
struct FormPartTests {
    // MARK: - Public
    @Test("the form parts read as the web parts do: switch, combobox, radiogroup, spinbutton, steps, key cell, chip")
    func formPartsRead() throws {
        let choices = [PartChoice("small", label: "Small"), PartChoice("large", label: "Large")]
        let root = VStack(alignment: .leading, spacing: 4) {
            DeckitToggle(isOn: .constant(true), label: "Show hidden")
            DeckitToggle(isOn: .constant(false), label: "Sync", isEnabled: false)
            DeckitSelect(selection: .constant("large"), label: "Size", choices: choices)
            DeckitSegmented(selection: .constant("small"), label: "Width", choices: choices)
            DeckitStepper(value: .constant(13), label: "Text size", range: 9...24, unit: " pt")
            DeckitKeyRecorder(
                "Open Switcher",
                keystroke: Keystroke(code: "KeyK", meta: true, shift: true),
                record: { _, _ in Off {} },
                recorded: { _ in }
            )
            DeckitChip("Beta") {}
            DeckitSection("General") {
                DeckitSelectableText("Version 1.0")
            }
        }
        let read = try Self.lines(root).map { line in
            [Self.member(line, "role"), Self.member(line, "name"), Self.member(line, "states")]
        }
        let none: JSONValue = .array([])
        let states = { (words: [String]) in JSONValue.array(words.map(JSONValue.string)) }
        #expect(read == [
            [.string("switch"), .string("Show hidden"), states(["checked"])],
            [.string("switch"), .string("Sync"), states(["disabled", "unchecked"])],
            [.string("combobox"), .string("Size"), states(["not expanded", "haspopup=listbox", "value \"Large\""])],
            [.string("radiogroup"), .string("Width"), none],
            [.string("radio"), .string("Small"), states(["checked"])],
            [.string("radio"), .string("Large"), states(["unchecked"])],
            [.string("button"), .string("Decrease"), none],
            [.string("spinbutton"), .string("Text size"), states(["value \"13 pt\""])],
            [.string("button"), .string("Increase"), none],
            [.string("button"), .string("Open Switcher"), states(["not pressed", "value \"⇧⌘K\""])],
            [.string("text"), .string("Beta"), nil],
            [.string("button"), .string("Remove Beta"), none],
            [.string("group"), .string("General"), none],
            [.string("text"), .string("General"), nil],
            [.string("text"), .string("Version 1.0"), states(["selectable"])]
        ])
    }

    @Test("a stepper rounds to its step and keeps within its range")
    func stepperClamps() {
        #expect(DeckitStepper.clamp(12.4, range: 9...24, step: 1) == 12)
        #expect(DeckitStepper.clamp(30, range: 9...24, step: 1) == 24)
        #expect(DeckitStepper.clamp(1, range: 9...24, step: 1) == 9)
        #expect(DeckitStepper.clamp(0.37, range: 0...1, step: 0.25) == 0.25)
    }

    @Test("a key cell shows a keystroke as its symbols and key")
    func keystrokeWords() {
        #expect(DeckitKeyRecorder.words(Keystroke(code: "KeyK", meta: true)) == "⌘K")
        #expect(DeckitKeyRecorder.words(Keystroke(code: "Digit1", control: true, alt: true)) == "⌃⌥1")
        #expect(DeckitKeyRecorder.words(Keystroke(code: "Space", shift: true)) == "⇧Space")
    }

    // MARK: - Private
    private static func lines(_ root: some View) throws -> [JSONValue] {
        let reading = SurfaceReading(size: { CGSize(width: 400, height: 600) }) { _, _ in }
        let framed = root
            .frame(width: 400, alignment: .topLeading)
            .coordinateSpace(.named(SurfaceReading.space))
            .onPreferenceChange(ReadParts.self) { parts in
                MainActor.assumeIsolated { reading.update(parts) }
            }
        let window = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 400, height: 600),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: framed)
        window.contentView?.layoutSubtreeIfNeeded()
        defer { window.close() }
        let outline = try #require(reading.answer("outline({})"))
        guard case let .array(lines)? = member(outline, "lines") else { return [] }
        return lines
    }

    private static func member(_ value: JSONValue?, _ name: JSONName) -> JSONValue? {
        guard case let .object(members)? = value else { return nil }
        return members[name]
    }
}
