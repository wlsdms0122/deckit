//
//  Rect.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A rect on the stage, `x` and `y` its top left.
public struct Rect: Hashable, Sendable {
    // MARK: - Property
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public var size: Size { Size(width: width, height: height) }

    // MARK: - Initializer
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public init(x: Double, y: Double, size: Size) {
        self.init(x: x, y: y, width: size.width, height: size.height)
    }

    // MARK: - Public
    // Each of its numbers rounded to the nearest whole, a half up.
    public func rounded() -> Rect {
        Rect(x: x.halfUp, y: y.halfUp, width: width.halfUp, height: height.halfUp)
    }

    public func contains(_ point: Point) -> Bool {
        point.x >= x && point.x < x + width && point.y >= y && point.y < y + height
    }
}
