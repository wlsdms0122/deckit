//
//  Presentation.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// What a part of the kit floats over the surface's content while it is open: its content, placed `gap` under the
// bounds of what opened it, and how it closes.
struct Presentation {
    // MARK: - Property
    let id: UUID
    let anchor: Anchor<CGRect>
    let content: AnyView
    let close: () -> Void
    var gap: Double = 4
}
