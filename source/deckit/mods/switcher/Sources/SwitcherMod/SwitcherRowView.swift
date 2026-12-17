//
//  SwitcherRowView.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The apps row shown while the chord to the next app is held: each app open, the picked one marked.
struct SwitcherRowView: View {
    // MARK: - Property
    @ObservedObject var board: SwitcherRowBoard

    // MARK: - Public
    var body: some View {
        DeckitModal(name: "Apps") {
            HStack(spacing: 4) {
                ForEach(Array(board.apps.enumerated()), id: \.element.id) { index, app in
                    Button {
                        board.onChoose(index)
                    } label: {
                        DeckitAppIcon(app.icon, size: .grid, alt: app.name)
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(index == board.at ? Color.primary.opacity(0.15) : .clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(app.name)
                    .accessibilityAddTraits(index == board.at ? .isSelected : [])
                    .onHover { inside in
                        if inside { board.onPoint(index) }
                    }
                }
            }
            .padding(8)
        }
    }
}
