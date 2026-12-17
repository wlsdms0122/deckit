//
//  PressModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A view pressed as a button: a press takes its window's focus and calls `action`, Return or Space presses it while it
// holds the focus, a ring in `focus` is drawn round it then, and the part it marks reads `focused`. A focus it is
// given by its window with no press is not held.
struct PressModifier: ViewModifier {
    // MARK: - Property
    let action: () -> Void
    @Environment(\.shellLook) private var look
    @FocusState private var isFocused: Bool
    @State private var isPressed = false

    // MARK: - Public
    func body(content: Content) -> some View {
        Button {
            press()
        } label: {
            content
                .environment(\.readFocused, isHeld)
                .overlay(
                    RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                        .strokeBorder(look.token.focus.color, lineWidth: 2)
                        .opacity(isHeld ? 1 : 0)
                )
        }
        .buttonStyle(.plain)
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onChange(of: isFocused) { _, focused in
            if !focused { isPressed = false }
        }
        .onKeyPress(keys: [.return, .space]) { _ in
            guard isHeld else { return .ignored }
            press()
            return .handled
        }
    }

    // MARK: - Private
    private var isHeld: Bool {
        isFocused && isPressed
    }

    private func press() {
        isPressed = true
        isFocused = true
        action()
    }
}
