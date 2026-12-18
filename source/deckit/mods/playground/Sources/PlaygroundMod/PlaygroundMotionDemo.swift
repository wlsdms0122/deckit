//
//  PlaygroundMotionDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The kit's motion at work: a card coming and going along each way, and a dot moved by each spring.
struct PlaygroundMotionDemo: View {
    // MARK: - Property
    let id: String
    @State private var isShown = true
    @State private var isMoved = false
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "motion": motion
            case "springs": springs
            default: EmptyView()
            }
        }
    }

    // MARK: - Private
    @ViewBuilder
    private var motion: some View {
        DeckitButton(isShown ? "Hide" : "Show", size: .small) { isShown.toggle() }
        PlaygroundBox("From below") {
            card(DeckitMotion.way(y: 12))
        }
        PlaygroundBox("Swelling") {
            card(DeckitMotion.way(scale: 0.9))
        }
        PlaygroundBox("From the side") {
            card(DeckitMotion.way(x: -24))
        }
        PlaygroundBox("Reduced, a fade only") {
            card(DeckitMotion.way(y: 12, reduced: true))
        }
    }

    @ViewBuilder
    private var springs: some View {
        DeckitButton("Move", size: .small) { isMoved.toggle() }
        PlaygroundBox("Enter") { dot(DeckitToken.enter) }
        PlaygroundBox("Exit") { dot(DeckitToken.exit) }
        PlaygroundBox("Move") { dot(DeckitToken.move) }
        PlaygroundBox("Press") { dot(DeckitToken.press) }
    }

    private func card(_ way: AnyTransition) -> some View {
        ZStack {
            if isShown {
                RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                    .fill(look.token.focus.color)
                    .frame(width: 120, height: 36)
                    .transition(way)
            }
        }
        .frame(height: 44)
    }

    private func dot(_ motion: TokenMotion) -> some View {
        HStack {
            if isMoved { Spacer() }
            Circle()
                .fill(look.token.focus.color)
                .frame(width: 16, height: 16)
            if !isMoved { Spacer() }
        }
        .animation(motion.animation, value: isMoved)
    }
}
