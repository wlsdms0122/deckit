//
//  HandlerRowView.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// A handler row drawn as the web's: its position, its name, what it trails with, and the Owner chip where it owns.
struct HandlerRowView: View {
    // MARK: - Property
    let row: HandlerRow
    @Environment(\.shellLook) private var look

    var body: some View {
        HStack(spacing: 8) {
            DeckitText(row.position)
                .foregroundStyle(look.token.muted.color)
                .frame(width: 16, alignment: .trailing)
            DeckitText(row.label)
                .foregroundStyle((row.isMuted ? look.token.muted : look.token.text).color)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !row.trailing.isEmpty {
                DeckitText(row.trailing)
                    .foregroundStyle(look.token.muted.color)
                    .lineLimit(1)
            }
            if row.isOwner {
                DeckitChip("Owner")
            }
        }
        .frame(minHeight: 32)
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .help(row.help)
    }
}
