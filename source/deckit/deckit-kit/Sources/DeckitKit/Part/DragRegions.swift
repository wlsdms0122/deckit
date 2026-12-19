//
//  DragRegions.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The rects of a surface's content that drag the window it is in, each in the content, in the order its views list
// them.
struct DragRegions: PreferenceKey {
    // MARK: - Property
    static let defaultValue: [CGRect] = []

    // MARK: - Public
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}
