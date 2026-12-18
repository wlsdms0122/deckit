//
//  SwitcherBreath.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The glow of a Now row that asks for attention: it breathes three times in `colour`, fading, each swell and each ebb
// on the `press` spring, so it rests at every turn and never passes its peak. Still while less motion is asked for.
struct SwitcherBreath: View {
    // MARK: - Property
    static let turns: [SwitcherBreathTurn] = [
        SwitcherBreathTurn(at: 0, strength: 1),
        SwitcherBreathTurn(at: 0.17, strength: 0),
        SwitcherBreathTurn(at: 0.34, strength: 0.65),
        SwitcherBreathTurn(at: 0.5, strength: 0),
        SwitcherBreathTurn(at: 0.67, strength: 0.35),
        SwitcherBreathTurn(at: 0.83, strength: 0)
    ]
    static let length = 2.7

    let colour: Color

    @Environment(\.accessibilityReduceMotion) private var isReduced
    @State private var strength = 0.0

    // MARK: - Public
    var body: some View {
        Rectangle()
            .fill(colour)
            .opacity(strength)
            .allowsHitTesting(false)
            .task {
                guard !isReduced else { return }
                var at = 0.0
                for turn in Self.turns {
                    try? await Task.sleep(for: .seconds((turn.at - at) * Self.length))
                    at = turn.at
                    withAnimation(DeckitToken.press.animation) { strength = turn.strength }
                }
            }
    }
}
