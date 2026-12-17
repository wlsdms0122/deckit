//
//  DrawnRegions.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The rects an overlay draws its presentations in, in its own points, in the order they are laid.
struct DrawnRegions: PreferenceKey {
    // MARK: - Property
    static var defaultValue: [CGRect] { [] }

    // MARK: - Public
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}
