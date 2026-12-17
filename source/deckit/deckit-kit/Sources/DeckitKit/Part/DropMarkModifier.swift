//
//  DropMarkModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

struct DropMarkModifier: ViewModifier {
    // MARK: - Property
    let mark: String
    @Environment(DragArea.self) private var area: DragArea?
    @Environment(\.shellLook) private var look

    // MARK: - Public
    func body(content: Content) -> some View {
        let place = area?.held?.place
        let lit = place?.mark == mark ? place : nil
        return content.overlay {
            if let lit {
                RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                    .strokeBorder(
                        lit.stays ? look.token.muted.color.opacity(0.6) : look.token.focus.color,
                        lineWidth: lit.stays ? 1.5 : 2
                    )
                    .allowsHitTesting(false)
            }
        }
    }
}
