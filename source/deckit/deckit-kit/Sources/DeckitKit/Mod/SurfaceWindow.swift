//
//  SurfaceWindow.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import AppKit

// The borderless window a surface's content lives in, out of sight: it may become key, and `onChange` hears each time
// a view in it needs display.
@MainActor
final class SurfaceWindow: NSWindow {
    // MARK: - Property
    private static let deleteCharacter = "\u{7F}"
    private static let backspaceCharacter = "\u{08}"

    var onChange: (() -> Void)?
    // Whether a key went through every responder untaken, or was bound to no command, since it was last cleared.
    var missed = false
    override var canBecomeKey: Bool { true }
    override var viewsNeedDisplay: Bool {
        didSet {
            if viewsNeedDisplay { onChange?() }
        }
    }

    // MARK: - Public
    // A key event of `type` for this window, as a seat's key is made: the delete character Backspace carries, without
    // Control, is made the backspace character SwiftUI's `.delete` names; AppKit binds both to `deleteBackward:`.
    func keyEvent(
        _ type: NSEvent.EventType,
        characters: String,
        modifiers: NSEvent.ModifierFlags,
        code: UInt16,
        isARepeat: Bool
    ) -> NSEvent? {
        let made = characters == Self.deleteCharacter && !modifiers.contains(.control)
            ? Self.backspaceCharacter
            : characters
        return NSEvent.keyEvent(
            with: type,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: windowNumber,
            context: nil,
            characters: made,
            charactersIgnoringModifiers: made,
            isARepeat: isARepeat,
            keyCode: code
        )
    }

    override func noResponder(for eventSelector: Selector) {
        missed = true
    }

    override func doCommand(by selector: Selector) {
        if selector == NSSelectorFromString("noop:") { missed = true }
        super.doCommand(by: selector)
    }
}
