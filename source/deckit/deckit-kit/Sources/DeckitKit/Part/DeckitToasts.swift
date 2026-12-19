//
//  DeckitToasts.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// The toasts of `stack` as `ui.toast` lays them over a page: stacked at its bottom right, `margin` from its edges and
// `gap` apart, the newest nearest the edge, each at most `width` wide; a toast's close takes it off the stack.
public struct DeckitToasts: View {
    // MARK: - Property
    static let margin = 12.0
    static let gap = 8.0
    static let width = 360.0

    @Binding private var stack: ToastStack

    public var body: some View {
        VStack(alignment: .trailing, spacing: Self.gap) {
            ForEach(stack.notes) { note in
                DeckitToast(note.text, kind: note.kind, action: note.action) {
                    stack.close(note.id)
                }
                .frame(maxWidth: Self.width, alignment: .trailing)
            }
        }
        .padding(Self.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    // MARK: - Initializer
    public init(stack: Binding<ToastStack>) {
        _stack = stack
    }
}
