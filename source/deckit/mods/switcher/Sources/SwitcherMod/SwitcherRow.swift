//
//  SwitcherRow.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// A row of the list: an app with its icon and, while it is open, its menu to quit it; an action, which gives no icon,
// with the Switcher's action glyph and its hint.
struct SwitcherRow: View {
    // MARK: - Property
    static let actionGlyph = "play"
    static let glyphSide = 20.0

    let item: SwitcherItem
    let onQuit: () -> Void

    @State private var isMenuShown = false

    // MARK: - Public
    var body: some View {
        HStack(spacing: 8) {
            if let app = item.app {
                DeckitAppIcon(app.icon, alt: "\(app.name) icon")
            } else if item.action != nil {
                Image(systemName: DeckitIcon.symbols[Self.actionGlyph] ?? Self.actionGlyph)
                    .font(.system(size: 14))
                    .foregroundStyle(.tertiary)
                    .frame(width: Self.glyphSide, height: Self.glyphSide)
                    .read(role: "img", name: "Action")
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
