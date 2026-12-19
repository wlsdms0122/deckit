//
//  DragAreaModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

struct DragAreaModifier: ViewModifier {
    // MARK: - Property
    // Where the label hangs from the pointer, as the page's.
    private static let grab = CGPoint(x: -12, y: -14)
    @State private var area = DragArea()
    @FocusState private var isFocused: Bool

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .environment(area)
            .coordinateSpace(.named(DragArea.space))
            .overlay(alignment: .topLeading) {
                if let held = area.held {
                    DragLabel(carried: held.carried)
                        .offset(x: held.point.x - Self.grab.x, y: held.point.y - Self.grab.y)
                        .allowsHitTesting(false)
                }
            }
            .focusable(interactions: .edit)
            .focused($isFocused)
            .focusEffectDisabled()
            .onChange(of: area.held?.id) { _, id in
                if id != nil { isFocused = true }
            }
            .onKeyPress(.escape) {
                guard area.held != nil else { return .ignored }
                area.cancel()
                return .handled
            }
    }
}
