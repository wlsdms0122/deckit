//
//  Animating.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// Whether any part a surface's content marks as animating says it runs.
struct Animating: PreferenceKey {
    // MARK: - Property
    static let defaultValue = false

    // MARK: - Public
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}
