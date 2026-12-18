//
//  KeyboardSectionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The Keyboard section, as the web's: how many shortcuts conflict, then a card for the app and one for each mod, each
// shortcut a line of its title, where it runs, its key cell, a button back to its default where changed, and its
// issues under it.
struct KeyboardSectionView: View {
    // MARK: - Property
    @ObservedObject var board: SettingsBoard

    var body: some View {
        let keyboard = board.keyboard
        VStack(alignment: .leading, spacing: 6) {
            DeckitText(KeyboardKeys.description)
                .opacity(0.7)
                .padding(.horizontal, 4)
            if let conflicts = keyboard.conflicts {
                DeckitChip(conflicts)
            }
            DeckitSection("Keyboard") {
                ForEach(keyboard.cards) { card in
                    VStack(alignment: .leading, spacing: 2) {
                        DeckitText(card.name)
                            .bold()
                            .padding(.vertical, 4)
                        ForEach(card.shortcuts) { shortcut in
                            line(shortcut)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
                }
            }
        }
    }

    // MARK: - Private
    private func line(_ shortcut: KeyboardShortcut) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                DeckitText(shortcut.title)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !shortcut.scope.isEmpty {
                    DeckitText(shortcut.scope)
                        .opacity(0.6)
                }
                if let keys = board.keys {
                    DeckitKeyRecorder(shortcut.title, keystroke: shortcut.keystroke, keys: keys) { keystroke in
                        board.onKey(shortcut, keystroke)
                    }
                }
                DeckitIconButton(
                    symbol: "arrow.counterclockwise",
                    title: "Back to \(shortcut.defaultChord)",
                    size: .small,
                    muted: true
                ) {
                    board.onReset(shortcut)
                }
                .opacity(shortcut.isChanged ? 1 : 0)
                .disabled(!shortcut.isChanged)
            }
            .frame(minHeight: 30)
            ForEach(shortcut.issues, id: \.self) { issue in
                DeckitText(issue)
                    .foregroundStyle(.red)
            }
        }
    }
}
