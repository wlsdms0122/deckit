//
//  View+Animating.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view marked as a part that animates while `running`: its surface is rendered each tick while any marked
    // part runs, as nothing tells an animation's frames otherwise, and once more as the last one stops.
    public func animating(_ running: Bool) -> some View {
        background(Color.clear.preference(key: Animating.self, value: running))
    }
}
