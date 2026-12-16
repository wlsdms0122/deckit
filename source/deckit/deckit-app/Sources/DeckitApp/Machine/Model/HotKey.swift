//
//  HotKey.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import Carbon.HIToolbox
import DeckitShell

// A keystroke as the machine's hot keys take it: its key's code and its modifiers' mask.
struct HotKey: Equatable, Sendable {
    // MARK: - Property
    let code: UInt32
    let modifiers: UInt32

    // MARK: - Initializer
    // Nil where the keystroke's key has no code on the machine.
    init?(_ keystroke: Chord.Keystroke) {
        guard let key = KeyCode(name: keystroke.code) else { return nil }
        code = UInt32(key.value)
        var modifiers = 0
        if keystroke.meta { modifiers |= cmdKey }
        if keystroke.control { modifiers |= controlKey }
        if keystroke.alt { modifiers |= optionKey }
        if keystroke.shift { modifiers |= shiftKey }
        self.modifiers = UInt32(modifiers)
    }
}
