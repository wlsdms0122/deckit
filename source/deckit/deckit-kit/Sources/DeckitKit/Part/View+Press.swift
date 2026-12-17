//
//  View+Press.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view pressed as a button calling `action`, holding its window's focus once pressed. A part marked on the
    // view with `read(role:name:states:)` before this reads `focused` while it holds it.
    public func press(_ action: @escaping () -> Void) -> some View {
        modifier(PressModifier(action: action))
    }
}
