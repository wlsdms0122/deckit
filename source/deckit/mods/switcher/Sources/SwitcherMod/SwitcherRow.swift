//
//  SwitcherRow.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// A row of the list: an app with its icon and, while it is open, its menu to quit it; an action with its hint.
struct SwitcherRow: View {
    // MARK: - Property
    let item: SwitcherItem
    let onQuit: () -> Void

    @State private var isMenuShown = false

    // MARK: - Public
    var body: some View {
        HStack(spacing: 8) {
            if let app = item.app {
                DeckitAppIcon(app.icon)
            }
            Text(item.label)
            Spacer(minLength: 0)
            if !item.hint.isEmpty {
                Text(item.hint)
                    .foregroundStyle(.secondary)
            }
            if item.app?.open == true {
                Button {
                    isMenuShown = true
                } label: {
                    Image(systemName: DeckitIcon.symbols["ellipsis"] ?? "ellipsis")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("More for \(item.label)")
                .deckitMenu(isPresented: $isMenuShown, items: [MenuItem("Quit", run: onQuit)])
            }
        }
    }
}
