//
//  View+ContextMenu.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view with a menu a press of the secondary button opens where it fell, of the items `items` gives then;
    // none opens where it gives none. The surface's presentation layer draws it, as a `MenuButton`'s.
    public func deckitContextMenu(items: @escaping () -> [MenuItem]) -> some View {
        modifier(ContextMenuModifier(items: items))
    }
}
