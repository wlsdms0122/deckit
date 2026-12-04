//
//  Point.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A point on the stage, in its points from the top left.
public struct Point: Hashable, Sendable {
    // MARK: - Property
    public var x: Double
    public var y: Double

    // MARK: - Initializer
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}
