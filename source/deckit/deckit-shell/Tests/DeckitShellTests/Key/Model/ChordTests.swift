//
//  ChordTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Foundation
import Deck
@testable import DeckitShell

// The shell's keys and how a chord reads, from cli/test/key.js's checks of the chord table, how a chord reads and a
// chord's scope: each `#expect` one of its checks on the same inputs, named as it.
@Suite("Chord")
struct ChordTests {
    // MARK: - Test
    @Test("the shell's keys are listed in order, each with its default and the chord set for it, as kept")
    func listed() {
        // Given
        let state: [String: Any] = [
            "closeWindow": ["code": "KeyB", "meta": true], "gone": NSNull(), "cycleWindows": "none",
        ]

        // When
        let kept = Chord.keptOf(.of(state))
        let listed = Chord.keys.map { (key: $0, keystroke: kept[$0.id] ?? $0.keystroke) }

        // Then
        #expect(
            listed.map(\.key.id).joined(separator: ",")
                == "closeWindow,minimizeWindow,cycleWindows,tileLeft,tileRight,tileFill,tileTopLeft,tileTopRight,"
                + "tileBottomLeft,tileBottomRight,restoreWindow,nextSpace,previousSpace"
                && listed[0].keystroke == Chord.Keystroke(code: "KeyB", meta: true)
                && listed[0].key.keystroke.code == "KeyW"
                && listed[2].keystroke?.code == "Backquote",
            "the shell's keys are listed in order, each with its default and the chord set for it, as kept"
        )
    }

    @Test("a chord reads as a person reads it")
    func written() {
        // Given
        let chordOf = { (id: String) in
            Chord.keys.first { $0.id == id }.map { Chord.written($0.keystroke) } ?? ""
        }

        // When, then
        #expect(
            chordOf("minimizeWindow") == "⌘M"
                && chordOf("cycleWindows") == "⌘`"
                && chordOf("tileLeft") == "⌃⌥←"
                && chordOf("tileTopRight") == "⌃⌥I"
                && chordOf("gone") == "",
            "a chord reads as a person reads it"
        )
    }

    @Test("a chord's scope picks its permission, and what names none the scope app's")
    func scope() {
        // Given
        let asked: [Any] = [
            ["scope": "app"], ["scope": "global"], ["scope": "other"], ["scope": 5],
            [String: Any](), NSNull(), "global",
        ]

        // When
        let picked = asked.map { Chord.permissionOf(.of($0)) }

        // Then
        #expect(
            picked.joined(separator: ",")
                == "deckit.app-keys,system.global-keys,deckit.app-keys,deckit.app-keys,deckit.app-keys,"
                + "deckit.app-keys,deckit.app-keys",
            "a chord's scope picks its permission, and what names none the scope app's"
        )
    }
}
