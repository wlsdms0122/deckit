//
//  SchemesSectionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// The URL Schemes section, as the web's: a card per scheme `deckit/urls` lists, its menu choosing what opens it, the
// mods that open it in turn and what opens it outside the app after them. A choice the service refused is told on its
// card.
struct SchemesSectionView: View {
    // MARK: - Property
    @ObservedObject var board: SettingsBoard
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DeckitText(
                "Addresses by their scheme, and the mods that open them. Mods are offered an address in turn, the one "
                    + "you choose first, and one may pass. When every mod passes, \(KeyboardKeys.appName) opens it "
                    + "the default way, for a scheme it has one for, or you choose to open it that way at once."
            )
            .opacity(0.7)
            .padding(.horizontal, 4)
            ForEach(board.schemes) { card in
                DeckitSection(card.name) {
                    HStack(spacing: 8) {
                        DeckitText(card.description)
                            .foregroundStyle(look.token.muted.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        DeckitSelect(selection: choice(card), label: "Opens \(card.name)", choices: card.choices)
                    }
                    if card.rows.isEmpty {
                        DeckitText("No mod opens these.")
                            .foregroundStyle(look.token.muted.color)
                            .padding(.leading, 40)
                    }
                    ForEach(card.rows) { row in
                        HandlerRowView(row: row)
                    }
                    HandlerRowView(row: card.defaultRow)
                    if let refusal = board.schemeRefusals[card.id] {
                        DeckitText(refusal)
                            .foregroundStyle(look.token.alertInk.color)
                            .padding(.leading, 40)
                    }
                }
            }
        }
    }

    // MARK: - Private
    private func choice(_ card: SchemeCard) -> Binding<String> {
        Binding(get: { card.chosen }, set: { value in board.onChooseScheme(card.id, value) })
    }
}
