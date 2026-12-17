//
//  DeckitField.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A text field, as `ui.field` draws one: `glyph` before the text, a clear button after it where `clearable` and it
// holds text, `submit` told the text as Return is pressed. It is read as a `textbox` named by `label`, or by its
// placeholder where none is given, with its value.
public struct DeckitField<Glyph: View>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @Binding private var text: String
    private let label: String
    private let placeholder: String
    private let clearable: Bool
    private let glyph: Glyph
    private let submit: (String) -> Void

    public var body: some View {
        let token = look.token
        HStack(spacing: 6) {
            glyph.foregroundStyle(token.muted.color)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(DeckitToken.body.font)
                .foregroundStyle(token.text.color)
                .onSubmit { submit(text) }
            if clearable, !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(token.muted.color)
                }
                .buttonStyle(.plain)
                .help("Clear")
                .read(role: "button", name: "Clear")
            }
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 28)
        .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(token.hover.color))
        .read(role: "textbox", name: label.isEmpty ? placeholder : label, value: text)
    }

    // MARK: - Initializer
    public init(
        text: Binding<String>,
        label: String = "",
        placeholder: String = "",
        clearable: Bool = false,
        @ViewBuilder glyph: () -> Glyph,
        submit: @escaping (String) -> Void = { _ in }
    ) {
        _text = text
        self.label = label
        self.placeholder = placeholder
        self.clearable = clearable
        self.glyph = glyph()
        self.submit = submit
    }
}
