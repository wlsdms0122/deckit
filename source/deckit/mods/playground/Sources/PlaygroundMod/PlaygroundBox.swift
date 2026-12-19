//
//  PlaygroundBox.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// One kind, size or state of a part: its `title` over the part, in a bordered box.
struct PlaygroundBox<Content: View>: View {
    // MARK: - Property
    private let title: String
    private let content: Content
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(look.token.muted.color)
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                .strokeBorder(look.token.hover.color)
        )
    }

    // MARK: - Initializer
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
}
