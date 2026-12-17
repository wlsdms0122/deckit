//
//  Presentations.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// The presentations open in a surface's content, in the order its views are laid.
struct Presentations: PreferenceKey {
    // MARK: - Property
    static var defaultValue: [Presentation] { [] }

    // MARK: - Public
    static func reduce(value: inout [Presentation], nextValue: () -> [Presentation]) {
        value.append(contentsOf: nextValue())
    }
}
