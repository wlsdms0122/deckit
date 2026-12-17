//
//  PlacedPresentation.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A presentation open in a surface's content, with the bounds of what opened it in the content's points and its gap
// under them.
struct PlacedPresentation {
    // MARK: - Property
    let id: UUID
    let bounds: CGRect
    let content: AnyView
    let close: () -> Void
    var gap: Double = 4
}
