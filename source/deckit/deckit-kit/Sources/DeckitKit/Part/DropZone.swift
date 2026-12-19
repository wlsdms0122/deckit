//
//  DropZone.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Deck
import Foundation

// A drop target as its drag area knows it: its kind, its frame in the area, and what it answers and takes.
struct DropZone {
    // MARK: - Property
    let kind: String
    let frame: CGRect
    let placeAt: (CGPoint, JSONValue) -> DropPlace?
    let onDrop: (JSONValue, DropPlace) -> Void

    // MARK: - Public
    // The place under `point` of the area for what `carried` is, nil where the zone is not or answers none.
    func place(at point: CGPoint, for carried: DragCarried) -> DropPlace? {
        guard carried.kind == kind, frame.contains(point) else { return nil }
        return placeAt(CGPoint(x: point.x - frame.minX, y: point.y - frame.minY), carried.payload)
    }
}
