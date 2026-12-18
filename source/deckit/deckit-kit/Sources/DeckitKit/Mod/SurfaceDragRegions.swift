//
//  SurfaceDragRegions.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// The drag regions a surface's content marks, from its top left, told each time they change. A press of the primary
// button inside one drags the window, on a text field in it too, which takes the press all the same.
@MainActor
final class SurfaceDragRegions {
    // MARK: - Property
    var rects: [CGRect] = []

    // MARK: - Public
    // Whether a press of `button` at `point`, from the top left of the content, drags the window.
    func drags(at point: CGPoint, button: Int) -> Bool {
        button == 0 && rects.contains { $0.contains(point) }
    }
}
