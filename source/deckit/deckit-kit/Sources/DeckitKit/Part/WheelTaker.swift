//
//  WheelTaker.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics

// A part that takes the wheel: where it is laid in its surface, and what hears each turn over it.
struct WheelTaker {
    // MARK: - Property
    let frame: CGRect
    let action: (CGVector) -> Void
}
