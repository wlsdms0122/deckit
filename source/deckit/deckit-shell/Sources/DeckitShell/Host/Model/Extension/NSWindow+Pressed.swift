//
//  NSWindow+Pressed.swift
//  DeckitShell
//
//  Created by JSilver on 12/7/26.
//

import AppKit

extension NSWindow {
    // MARK: - Public
    // The view in it a press of the machine's pointer being handled now went down on; nil, where none is.
    var pressedView: NSView? {
        guard let event = NSApp.currentEvent, event.window === self,
            [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type),
            let frame = contentView?.superview
        else { return nil }

        return frame.hitTest(frame.convert(event.locationInWindow, from: nil))
    }
}
