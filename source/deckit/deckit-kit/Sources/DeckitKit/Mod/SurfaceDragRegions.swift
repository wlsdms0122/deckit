//
//  SurfaceDragRegions.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import AppKit

// The drag regions a surface's content marks, from its top left, told each time they change. A press of the primary
// button inside one drags the window, but where the view `view` hits there is a text field, which takes the press.
@MainActor
final class SurfaceDragRegions {
    // MARK: - Property
    var rects: [CGRect] = []

    // MARK: - Public
    // Whether a press of `button` at `point` in `view`, from its top left, drags the window.
    func drags(at point: CGPoint, button: Int, in view: NSView) -> Bool {
        guard button == 0, rects.contains(where: { $0.contains(point) }) else { return false }
        let hit = view.hitTest(CGPoint(x: point.x, y: view.bounds.height - point.y))
        return !(hit is NSTextField || hit is NSTextView)
    }
}
