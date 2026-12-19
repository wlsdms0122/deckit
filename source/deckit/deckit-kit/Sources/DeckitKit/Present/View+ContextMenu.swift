//
//  View+ContextMenu.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view with a menu a press of the secondary button opens at `point`, in the view's points from its top left,
    // or where the press fell where it is nil, of the items `items` gives then; none opens where it gives none. The
    // surface's presentation layer draws it, as a `MenuButton`'s.
    public func deckitContextMenu(at point: CGPoint? = nil, items: @escaping () -> [MenuItem]) -> some View {
        modifier(ContextMenuModifier(items: items, opening: point))
    }

    // The view with the menu of `items` open under its bounds while `isPresented`, or above them where it does not
    // fit under them, as `ui.menu` opens one under an anchor; running a row or a press outside it closes it.
    public func deckitMenu(isPresented: Binding<Bool>, items: [MenuItem]) -> some View {
        modifier(AnchoredMenuModifier(isPresented: isPresented, items: items))
    }
}
