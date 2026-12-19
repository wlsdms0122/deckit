//
//  DragHeld.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// The drag a drag area holds: what it carries, where the pointer is in the area and the place under it, if any.
struct DragHeld {
    // MARK: - Property
    let id: UUID
    let carried: DragCarried
    var point: CGPoint
    var place: DropPlace?
}
