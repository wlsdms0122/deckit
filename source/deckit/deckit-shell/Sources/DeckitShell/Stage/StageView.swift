//
//  StageView.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A stage's view: flipped, so its pages' frames are from its top left. A press of the machine's pointer on it where
// no page lies is told to `pressed` with its point in the view.
final class StageView: NSView {
    // MARK: - Property
    override var isFlipped: Bool { true }
    var pressed: (Point) -> Void = { _ in }

    // MARK: - Public
    override func mouseDown(with event: NSEvent) { told(event) }
    override func rightMouseDown(with event: NSEvent) { told(event) }
    override func otherMouseDown(with event: NSEvent) { told(event) }

    // MARK: - Private
    private func told(_ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        pressed(Point(x: point.x, y: point.y))
    }
}
