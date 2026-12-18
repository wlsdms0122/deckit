//
//  DeckitSelect.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A select, as `ui.select` draws one: a button showing the chosen choice's label that opens a list of `choices` under
// it, the chosen one checked; a pick sets `selection`. It is read as a `combobox` named by `label`, `expanded` or
// `not expanded`, with the chosen label as its value; open, its list reads as a `listbox` of `option`s, as tall as
// `listRows` rows at most and scrolled past them.
public struct DeckitSelect<Choice: Hashable>: View {
    // MARK: - Property
    static var listRows: Int { 10 }

    @Environment(\.shellLook) private var look
    @Binding private var selection: Choice
    @State private var id = UUID()
    @State private var isOpen = false
    private let label: String
    private let choices: [PartChoice<Choice>]

    public var body: some View {
        let token = look.token
        Button {
            isOpen.toggle()
        } label: {
            HStack(spacing: 6) {
                Text(chosen)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(token.muted.color)
            }
            .font(DeckitToken.body.font)
            .foregroundStyle(token.text.color)
            .padding(.horizontal, 8)
            .frame(minHeight: 24)
            .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(token.fill.color))
        }
        .buttonStyle(.plain)
        .read(
            role: "combobox",
            name: label,
            states: [isOpen ? "expanded" : "not expanded", "haspopup=listbox"],
            value: chosen
        )
        .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
            guard isOpen else { return [] }
            return [
                Presentation(
                    id: id,
                    anchor: anchor,
                    content: AnyView(
                        MenuList(name: label, items: items, isListbox: true, maxRows: Self.listRows) { item in
                            isOpen = false
                            item.run()
                        }
                    ),
                    close: { isOpen = false }
                )
            ]
        }
    }

    // MARK: - Initializer
    public init(selection: Binding<Choice>, label: String, choices: [PartChoice<Choice>]) {
        _selection = selection
        self.label = label
        self.choices = choices
    }

    // MARK: - Private
    private var chosen: String {
        choices.first { $0.value == selection }?.label ?? ""
    }

    private var items: [MenuItem] {
        choices.map { choice in
            MenuItem(choice.label, isChecked: choice.value == selection) { selection = choice.value }
        }
    }
}
