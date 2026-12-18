//
//  PopoverModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// A card of `card` open under the view's bounds while `isPresented`, as `ui.popover` shows one under an anchor: the
// surface's presentation layer draws it, and a press outside it or Escape puts it away. It reads as a `dialog` named
// `name`, as the page's popover reads.
struct PopoverModifier<Card: View>: ViewModifier {
    // MARK: - Property
    @Binding var isPresented: Bool
    let name: String
    let card: Card
    @Environment(\.shellLook) private var look
    @State private var id = UUID()

    // MARK: - Public
    func body(content: Content) -> some View {
        content.overlay {
            Color.clear
                .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                    guard isPresented else { return [] }
                    return [
                        Presentation(
                            id: id,
                            anchor: anchor,
                            content: AnyView(laid),
                            close: { isPresented = false }
                        )
                    ]
                }
                .allowsHitTesting(false)
        }
    }

    // MARK: - Private
    private var laid: some View {
        card
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: DeckitToken.controlRadius * 2)
                    .fill(look.token.elevated.color)
            )
            .onExitCommand { isPresented = false }
            .read(role: "dialog", name: name)
    }
}
