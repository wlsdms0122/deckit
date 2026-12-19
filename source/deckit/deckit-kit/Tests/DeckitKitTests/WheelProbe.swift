//
//  WheelProbe.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics

// What the parts of a test's surface heard of the wheel: the turn each took, and how far its scroll view's content
// is from the surface's top.
@MainActor
final class WheelProbe {
    // MARK: - Property
    var outer: CGVector?
    var inner: CGVector?
    var top: CGFloat?
}
