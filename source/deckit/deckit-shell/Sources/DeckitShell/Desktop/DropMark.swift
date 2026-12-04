//
//  DropMark.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// The tile a window dragged by its title bar takes let go now, laid on the stage over the windows at the tile's
// frame: a rounded rect tinted by the accent colour, rimmed by it, taking no pointer.
@MainActor
final class DropMark: NSView, StagePage {
    // MARK: - Property
    override var isFlipped: Bool { true }
    var view: NSView { self }
    var inputRegion: [CGRect]?
    let isClosed = false

    // MARK: - Lifecycle
    override func draw(_ dirtyRect: NSRect) {
        let rim = bounds.insetBy(dx: 0.5, dy: 0.5)
        let mark = NSBezierPath(roundedRect: rim, xRadius: Layout.radius, yRadius: Layout.radius)
        NSColor.controlAccentColor.withAlphaComponent(0.16).setFill()
        mark.fill()
        NSColor.controlAccentColor.withAlphaComponent(0.48).setStroke()
        mark.lineWidth = 1
        mark.stroke()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
