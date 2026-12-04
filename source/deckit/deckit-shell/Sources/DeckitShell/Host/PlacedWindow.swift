//
//  PlacedWindow.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// Stands at the frame it is put at: where it goes is the shell's to say, so the system does not pull it onto a
// display as it is shown. A view takes its keyboard only as `mayTake(view, pressed)` lets it, `pressed` the view a
// press of the machine's pointer being handled now went down on.
final class PlacedWindow: NSWindow {
    var mayTake: ((NSView, NSView?) -> Bool)?

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        guard let mayTake, let view = responder as? NSView else { return super.makeFirstResponder(responder) }

        return mayTake(view, pressed()) && super.makeFirstResponder(responder)
    }

    private func pressed() -> NSView? {
        guard let event = NSApp.currentEvent, event.window === self,
            [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type),
            let frame = contentView?.superview
        else { return nil }

        return frame.hitTest(frame.convert(event.locationInWindow, from: nil))
    }
}
