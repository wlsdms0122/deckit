//
//  ShellServicesTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
@testable import DeckitKit

// The shell's services a mod's settings read: its own keys and a recording of one, the machine's fonts and the
// app's, and the paths the shell answers, each as the shell tells them.
@Suite("Shell services")
@MainActor
struct ShellServicesTests {
    @Test("a key the shell lists reads its chord now and its default, none where it left one out")
    func keyRead() {
        let told: JSONValue = .object([
            "id": .string("show-desktop"),
            "name": .string("Show Desktop"),
            "defaultKeystroke": .object(["code": .string("KeyD"), "meta": .bool(true), "shift": .bool(true)])
        ])
        let key = ShellKey(told)

        #expect(key?.name == "Show Desktop")
        #expect(key?.defaultKeystroke == Keystroke(code: "KeyD", meta: true, shift: true))
        #expect(key?.keystroke == nil)
        #expect(ShellKey(.object(["name": .string("No id")])) == nil)
        #expect(Keystroke(.object(["code": .string("")])) == nil)
    }

    @Test("a keystroke crosses as the shell reads it, each modifier said")
    func keystrokeValue() {
        let keystroke = Keystroke(code: "Space", alt: true)

        #expect(Keystroke(keystroke.value) == keystroke)
        #expect(keystroke.value == .object([
            "code": .string("Space"),
            "meta": .bool(false),
            "control": .bool(false),
            "alt": .bool(true),
            "shift": .bool(false)
        ]))
        #expect(!keystroke.isBare)
        #expect(Keystroke(code: "Escape").isBare)
    }

    @Test("a recording hears the keys told under its id, until its off or the next recording")
    func keyRecording() throws {
        let keys = ShellKeys(nil)
        var first: [Keystroke] = []
        var second: [Keystroke] = []
        let recorded = Channels.ShellKey.recorded.name
        let press: (Int) -> JSONValue = { id in
            .object(["id": .number(Double(id)), "keystroke": .object(["code": .string("KeyK")])])
        }

        _ = try keys.record { keystroke in first.append(keystroke) }
        keys.heard(recorded, press(1))
        let off = try keys.record { keystroke in second.append(keystroke) }
        keys.heard(recorded, press(1))
        keys.heard(recorded, press(2))
        off()
        keys.heard(recorded, press(2))

        #expect(first == [Keystroke(code: "KeyK")])
        #expect(second == [Keystroke(code: "KeyK")])
    }

    @Test("the fonts the shell answers read as families and the text's face and size, a missing member none")
    func fontsRead() {
        let installed = InstalledFonts(.object([
            "families": .array([.string("Helvetica"), .string("Menlo"), .number(1)]),
            "monospaced": .array([.string("Menlo")])
        ]))
        let kept = TextFonts(.object(["size": .number(15)]))

        #expect(installed == InstalledFonts(families: ["Helvetica", "Menlo"], monospaced: ["Menlo"]))
        #expect(InstalledFonts(.null) == InstalledFonts(families: [], monospaced: []))
        #expect(kept == TextFonts(size: 15))
        #expect(TextFonts(text: "Menlo").value == ["text": .string("Menlo")])
    }

    @Test("paths the shell answers are its strings, none for any other answer")
    func pathsRead() {
        #expect(ShellFiles.paths(.array([.string("/a"), .null, .string("/b")])) == ["/a", "/b"])
        #expect(ShellFiles.paths(.null).isEmpty)
    }

    @Test("a handle whose lifecycle ended refuses each ask")
    func endedRefuses() async {
        await #expect(throws: DeckitError.self) { try await ShellKeys(nil).list() }
        await #expect(throws: DeckitError.self) { try await ShellFonts(nil).set(TextFonts(size: 13)) }
        await #expect(throws: DeckitError.self) { try await ShellFiles(nil).reveal("/a") }
        #expect(throws: DeckitError.self) { try ShellFonts(nil).installed() }
    }
}
