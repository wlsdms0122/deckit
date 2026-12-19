//
//  InterfacesSectionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// The Interfaces section, as the web's: a card per interface a mod provides or uses, its menu pinning its owner or
// clearing the pin, and its providers in their queue. A pin deckit refused is told on its card.
struct InterfacesSectionView: View {
    // MARK: - Property
    @ObservedObject var board: SettingsBoard
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DeckitText(
                "What mods offer each other, by name, and the mods that provide each. The mods that use one reach its "
                    + "owner: the first mod that provided it, unless you pin another."
            )
            .opacity(0.7)
            .padding(.horizontal, 4)
            ForEach(board.interfaces) { card in
                DeckitSection(card.id) {
                    HStack(spacing: 8) {
                        DeckitText(card.description)
                            .foregroundStyle(look.token.muted.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !card.rows.isEmpty {
                            DeckitSelect(selection: owner(card), label: "Owner of \(card.id)", choices: card.choices)
                        }
                    }
                    if card.rows.isEmpty {
                        DeckitText("No mod provides it.")
                            .foregroundStyle(look.token.muted.color)
                            .padding(.leading, 40)
                    }
                    ForEach(card.rows) { row in
                        HandlerRowView(row: row)
                    }
                    if let refusal = board.interfaceRefusals[card.id] {
                        DeckitText(refusal)
                            .foregroundStyle(look.token.alertInk.color)
                            .padding(.leading, 40)
                    }
                }
            }
        }
    }

    // MARK: - Private
    private func owner(_ card: InterfaceCard) -> Binding<String> {
        Binding(get: { card.chosen }, set: { id in board.onPin(card.id, id) })
    }
}
