//
//  PressModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A view pressed as a button: a press takes its window's focus and calls `action`, Return or Space presses it while it
// holds the focus, a ring in `focus` is drawn round it then, and the part it marks reads `focused`.
struct PressModifier: ViewModifier {
    // MARK: - Property
    let action: () -> Void
    @Environment(\.shellLook) private var look
    @FocusState private var isFocused: Bool

    // MARK: - Public
    func body(content: Content) -> some View {
        Button {
            press()
        } label: {
            content
                .environment(\.readFocused, isFocused)
                .overlay(
                    RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                        .strokeBorder(look.token.focus.color, lineWidth: 2)
                        .opacity(isFocused ? 1 : 0)
                )
        }
        .buttonStyle(.plain)
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.return, .space]) { _ in
            press()
            return .handled
        }
    }

    // MARK: - Private
    private func press() {
        isFocused = true
        action()
    }
}
