//
//  PlacedWindow.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// Stands at the frame it is put at: where it goes is the shell's to say, so the system does not pull it onto a
// display as it is shown.
final class PlacedWindow: NSWindow, KeyGated {
    var mayTake: ((NSView, NSView?) -> Bool)?

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        guard let mayTake, let view = responder as? NSView else { return super.makeFirstResponder(responder) }

        return mayTake(view, pressedView) && super.makeFirstResponder(responder)
    }
}
