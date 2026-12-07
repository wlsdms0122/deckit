//
//  RecordingMachineTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Foundation
@testable import DeckitShell

// The shell's half of the machine seam as a test stands it in: what it is asked is kept, and what it answers is
// the test's.
@Suite("RecordingMachine")
@MainActor
struct RecordingMachineTests {
    // MARK: - Test
    @Test("folders chosen are answered, one unless many are asked for, and each ask is kept")
    func folders() async {
        // Given
        let machine = RecordingMachine()
        machine.chosen = ["/a", "/b"]

        // When
        let one = await machine.chooseFolders(title: "Add", button: "Add", message: "Pick", multiple: false)
        let many = await machine.chooseFolders(title: "Add", button: "Add", message: "Pick", multiple: true)

        // Then
        #expect(
            one == ["/a"] && many == ["/a", "/b"]
                && machine.asked == ["folders Add Add Pick false", "folders Add Add Pick true"],
            "folders chosen are answered, one unless many are asked for, and each ask is kept"
        )
    }

    @Test("a held key hears its presses until it is let go, and a key held already is refused")
    func keys() {
        // Given
        let machine = RecordingMachine()
        let keystroke = Chord.Keystroke(code: "KeyK", meta: true, shift: true)
        var presses = 0

        // When
        let letGo = machine.hold(keystroke) { presses += 1 }
        let again = machine.hold(keystroke) {}
        machine.press(keystroke)
        letGo?()
        letGo?()
        machine.press(keystroke)

        // Then
        #expect(
            letGo != nil && again == nil && presses == 1
                && machine.asked == ["hold shift+meta+KeyK", "let go shift+meta+KeyK"],
            "a held key hears its presses until it is let go, and a key held already is refused"
        )
    }

    @Test("the displays and the appearance are the test's, and a change of the appearance is heard")
    func screen() {
        // Given
        let machine = RecordingMachine()
        let side = Rect(x: 1440, y: 0, width: 1920, height: 1080)
        var heard: [Bool] = []
        machine.appearance { heard.append(machine.dark) }

        // When
        machine.areas.append(side)
        machine.pointerOn = 1
        machine.turn(dark: true)
        machine.turn(dark: true)
        machine.turn(dark: false)

        // Then
        #expect(
            machine.areas.count == 2 && machine.pointerArea == side && heard == [true, false]
                && machine.asked.isEmpty,
            "the displays and the appearance are the test's, and a change of the appearance is heard"
        )
    }

    @Test("a reveal and the preview are kept as asked")
    func reveal() {
        // Given
        let machine = RecordingMachine()

        // When
        machine.reveal("/a/b.txt")
        machine.preview(file: "/a/b.txt", title: "b")
        machine.closePreview()

        // Then
        #expect(
            machine.asked == ["reveal /a/b.txt", "preview /a/b.txt b", "close preview"],
            "a reveal and the preview are kept as asked"
        )
    }

    // MARK: - Private
}
