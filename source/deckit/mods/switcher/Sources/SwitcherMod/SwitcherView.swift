//
//  SwitcherView.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The main window: a card of the quick pick of apps and actions.
struct SwitcherView: View {
    // MARK: - Property
    @ObservedObject var board: SwitcherBoard

    // MARK: - Public
    var body: some View {
        DeckitModal(name: "Switcher") {
            DeckitQuickPick(
                board.items,
                key: \.id,
                text: $board.text,
                active: $board.active,
                placeholder: "Search apps and actions",
                kind: { $0.kind == .heading ? .heading : .option },
                label: \.label,
                pick: { board.onPick($0) },
                height: { board.onHeight($0) },
                tallest: SwitcherScreen.tallest,
                drags: true,
                onClose: { board.onClose() }
            ) { item, _ in
                SwitcherRow(item: item, onQuit: { board.onQuit(item) })
            }
        }
        .onChange(of: board.text) { _, text in
            board.onQuery(text)
        }
    }
}
