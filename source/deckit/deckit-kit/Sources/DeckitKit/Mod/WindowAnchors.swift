//
//  WindowAnchors.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The anchors a surface's content marks, each at its rect in the content, in the order its views list them.
struct WindowAnchors: PreferenceKey {
    // MARK: - Property
    static let defaultValue: [WindowAnchorRect] = []

    // MARK: - Public
    static func reduce(value: inout [WindowAnchorRect], nextValue: () -> [WindowAnchorRect]) {
        value.append(contentsOf: nextValue())
    }
}
