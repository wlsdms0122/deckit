//
//  View+Popover.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view with a card of `card` open under it while `isPresented`, as `ui.popover` shows one: a press outside it
    // or Escape puts it away, and it reads as a `dialog` named `name`.
    public func deckitPopover<Card: View>(
        isPresented: Binding<Bool>,
        name: String,
        @ViewBuilder card: () -> Card
    ) -> some View {
        modifier(PopoverModifier(isPresented: isPresented, name: name, card: card()))
    }
}
