//
//  Size.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

public struct Size: Hashable, Sendable {
    // MARK: - Property
    public var width: Double
    public var height: Double

    // MARK: - Initializer
    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}
