//
//  MenuPlacement.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// Where a presentation goes against the box of what opened it in a room from its top left, as the web's `place` puts
// a list that fits its room: `gap` under the box, or above it where it does not fit under it, the room under it is
// under `low` and the room above is larger; no taller than the room on its side and `tallest`, `edge` inside the
// room's top and bottom and `margin` inside its sides.
enum MenuPlacement {
    static let margin = 8.0
    static let edge = 16.0
    static let tallest = 480.0
    static let low = 160.0

    static func origin(box: CGRect, gap: Double, size: CGSize, room: CGSize) -> CGPoint {
        let below = room.height - edge - (box.maxY + gap)
        let above = box.minY - gap - edge
        let isBelow = size.height <= below || below >= low || below >= above
        let height = min(size.height, max(0, min(isBelow ? below : above, tallest)))
        let y = isBelow ? box.maxY + gap : box.minY - gap - height
        return CGPoint(
            x: clamped(box.minX, low: margin, high: room.width - size.width - margin),
            y: clamped(y, low: edge, high: room.height - height - edge)
        )
    }

    private static func clamped(_ value: Double, low: Double, high: Double) -> Double {
        max(low, min(value, high))
    }
}
