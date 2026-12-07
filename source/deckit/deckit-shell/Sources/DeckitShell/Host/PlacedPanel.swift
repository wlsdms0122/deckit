//
//  PlacedPanel.swift
//  DeckitShell
//
//  Created by JSilver on 12/7/26.
//

import AppKit

// A panel with no bar that takes the keyboard all the same, and stands where it is put, as a PlacedWindow does. A
// panel answers Escape itself, which a page in it that left the key would count as handled: it passes the command on.
final class PlacedPanel: NSPanel, KeyGated {
    var mayTake: ((NSView, NSView?) -> Bool)?

    override var canBecomeKey: Bool { true }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        guard let mayTake, let view = responder as? NSView else { return super.makeFirstResponder(responder) }

        return mayTake(view, pressedView) && super.makeFirstResponder(responder)
    }

    override func cancelOperation(_ sender: Any?) {
        nextResponder?.doCommand(by: #selector(cancelOperation(_:)))
    }
}
