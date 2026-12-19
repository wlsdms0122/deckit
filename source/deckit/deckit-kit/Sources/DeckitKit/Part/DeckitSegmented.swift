//
//  DeckitSegmented.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A segmented control, as `ui.segmented` draws one: `choices` side by side, the chosen one on a thumb; a press sets
// `selection`. It is read as a `radiogroup` named by `label`, each choice a `radio` by its label, `checked` or
// `unchecked`.
public struct DeckitSegmented<Choice: Hashable>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @Binding private var selection: Choice
    @Namespace private var thumb
    private let label: String
    private let choices: [PartChoice<Choice>]

    public var body: some View {
        let token = look.token
        HStack(spacing: 2) {
            ForEach(choices, id: \.self) { choice in
                let isChosen = choice.value == selection
                Button {
                    selection = choice.value
                } label: {
                    Text(choice.label)
                        .font(DeckitToken.body.font)
                        .foregroundStyle(isChosen ? token.text.color : token.muted.color)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 22)
                        .background {
                            if isChosen {
                                RoundedRectangle(cornerRadius: DeckitToken.controlRadius - 1)
                                    .fill(token.elevated.color)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .read(role: "radio", name: choice.label, states: [isChosen ? "checked" : "unchecked"])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(token.fill.color))
        .animation(DeckitToken.move.animation, value: selection)
        .read(role: "radiogroup", name: label)
    }

    // MARK: - Initializer
    public init(selection: Binding<Choice>, label: String, choices: [PartChoice<Choice>]) {
        _selection = selection
        self.label = label
        self.choices = choices
    }
}
