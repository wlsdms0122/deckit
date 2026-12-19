//
//  DragLabel.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// The label a drag carries under the pointer: the thing's symbol and text on an opaque card, read as its text.
struct DragLabel: View {
    // MARK: - Property
    private static let widest: CGFloat = 240
    let carried: DragCarried
    @Environment(\.shellLook) private var look

    var body: some View {
        let token = look.token
        HStack(spacing: 6) {
            if let icon = carried.icon {
                Image(systemName: icon)
                    .foregroundStyle(token.muted.color)
            }
            Text(carried.text)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .font(DeckitToken.body.font)
        .foregroundStyle(token.text.color)
        .padding(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 10))
        .frame(maxWidth: Self.widest, alignment: .leading)
        .fixedSize()
        .background(
            RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                .fill(token.background.color)
                .shadow(color: .black.opacity(0.25), radius: 8, y: 2)
        )
        .read(role: "text", name: carried.text)
    }
}
