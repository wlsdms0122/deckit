//
//  DeckitMotion.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The motions of `ui.motion` a view's coming and going takes. A glide of what stays is the `move` token's animation
// on the value that lays it.
public enum DeckitMotion {
    // Comes on screen by the `enter` spring, fading in from `x`, `y` points away and `scale`, and goes by the quicker
    // `exit` spring along the same way. `reduced`, where the person asks for less motion, keeps only the fade.
    public static func way(x: Double = 0, y: Double = 0, scale: Double = 1, reduced: Bool = false) -> AnyTransition {
        let moved: AnyTransition = reduced
            ? .opacity
            : .opacity.combined(with: .offset(x: x, y: y)).combined(with: .scale(scale: scale))
        return .asymmetric(
            insertion: moved.animation(DeckitToken.enter.animation),
            removal: moved.animation(DeckitToken.exit.animation)
        )
    }
}
