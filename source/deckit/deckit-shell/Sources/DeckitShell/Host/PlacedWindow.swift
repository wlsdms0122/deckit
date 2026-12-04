//
//  PlacedWindow.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// Stands at the frame it is put at: where it goes is the shell's to say, so the system does not pull it onto a
// display as it is shown.
final class PlacedWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}
