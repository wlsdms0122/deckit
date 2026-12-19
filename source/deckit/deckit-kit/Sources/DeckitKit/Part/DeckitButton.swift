//
//  DeckitButton.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A text button, as `ui.button` draws one: `label` in the body type, `size` tall, in the look `variant` names, read
// as a `button` named by its label holding its label as text, as the page's button holds it in a span.
public struct DeckitButton: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    private let label: String
    private let size: ButtonSize
    private let variant: ButtonVariant
    private let action: () -> Void

    public var body: some View {
        let token = look.token
        let primary = variant == .primary
        Button(action: action) {
            Text(label)
                .font(DeckitToken.body.font)
                .lineLimit(1)
                .read(role: "text", name: label)
                .padding(.horizontal, 10)
                .frame(minHeight: size.height)
                .foregroundStyle(primary ? token.background.color : token.text.color)
                .background(
                    RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                        .fill(primary ? token.focus.color : token.hover.color)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .read(role: "button", name: label)
    }

    // MARK: - Initializer
    public init(
        _ label: String,
        size: ButtonSize = .medium,
        variant: ButtonVariant = .plain,
        action: @escaping () -> Void
    ) {
        self.label = label
        self.size = size
        self.variant = variant
        self.action = action
    }
}
