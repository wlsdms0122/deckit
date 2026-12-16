//
//  HotKeyTests.swift
//  DeckitAppTests
//
//  Created by JSilver on 12/16/26.
//

import Testing
import Carbon.HIToolbox
import DeckitShell
@testable import DeckitApp

// A keystroke as the machine's hot keys take it.
@Suite("HotKey")
struct HotKeyTests {
    // MARK: - Test
    @Test("a keystroke's key is its code and each modifier its mask's")
    func modifiers() {
        // Given
        let keystroke = Chord.Keystroke(code: "KeyK", meta: true, control: true, alt: true, shift: true)

        // When
        let hotKey = HotKey(keystroke)

        // Then
        #expect(
            hotKey?.code == UInt32(kVK_ANSI_K)
                && hotKey?.modifiers == UInt32(cmdKey | controlKey | optionKey | shiftKey),
            "the key is K's and every modifier is held"
        )
    }

    @Test("a keystroke of no modifier holds none")
    func bare() {
        // Given
        let keystroke = Chord.Keystroke(code: "F19")

        // When
        let hotKey = HotKey(keystroke)

        // Then
        #expect(hotKey?.code == UInt32(kVK_F19) && hotKey?.modifiers == 0, "the key is F19's alone")
    }

    @Test("a key with no code on the machine is no hot key")
    func unknown() {
        // Given
        let keystroke = Chord.Keystroke(code: "NoSuchKey", meta: true)

        // When
        let hotKey = HotKey(keystroke)

        // Then
        #expect(hotKey == nil, "no hot key")
    }
}
