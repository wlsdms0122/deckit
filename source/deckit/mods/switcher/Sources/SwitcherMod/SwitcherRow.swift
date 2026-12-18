//
//  SwitcherRow.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// A row of the list: an app with its icon and, while it is open, its menu to quit it; an action with its own icon,
// or, listed under its mod with none, the Switcher's action glyph, and its hint. A Now row leads with its own icon or
// its mod's app icon, its hint under its label, on a ground its tone washes, and breathes once where it asks for
// attention. A row inside a list an action opened shows only the icon it gives. The tone colours the glyph.
struct SwitcherRow: View {
    // MARK: - Property
    static let actionGlyph = "play"
    static let glyphSide = 20.0
    static let leadRadius = 10.0

    let item: SwitcherItem
    // The app icon of the action's mod, for a Now row that gives no icon.
    let modIcon: String
    let onQuit: () -> Void

    @Environment(\.shellLook) private var look
    @State private var isMenuShown = false

    // MARK: - Public
    var body: some View {
        if item.place == .now {
            lead
        } else {
            row
        }
    }

    // MARK: - Private
    private var row: some View {
        HStack(spacing: 8) {
            glyph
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

    private var lead: some View {
        let tone = item.action?.tone ?? .info
        return HStack(spacing: 11) {
            glyph
            VStack(alignment: .leading, spacing: 1) {
                Text(item.label)
                    .fontWeight(.semibold)
                if !item.hint.isEmpty {
                    Text(item.hint)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 11)
        .background((tone.wash(in: look.token) ?? look.token.fill).color)
        .overlay {
            if item.action?.attention == true {
                SwitcherBreath(colour: tone.peak(in: look.token).color)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Self.leadRadius))
    }

    @ViewBuilder
    private var glyph: some View {
        let action = item.action
        let side = item.place == .now ? AppIconSize.lead : .row
        let tint = action?.tone.glyph(in: look.token)?.color
        if let app = item.app {
            DeckitAppIcon(app.icon, alt: "\(app.name) icon")
        } else if let action, !action.icon.isEmpty {
            Group {
                if DeckitIcon.draws(action.icon) {
                    Image(systemName: DeckitIcon.symbols[action.icon] ?? action.icon)
                        .font(.system(size: 14))
                        .frame(width: side.points, height: side.points)
                } else {
                    DeckitAppIcon(action.icon, size: side)
                }
            }
            .foregroundStyle(tint ?? look.token.muted.color)
        } else if let action, item.place == .now {
            DeckitAppIcon(modIcon, size: .lead, alt: action.mod)
        } else if let action, item.place == .listed, action.isRunnable {
            Image(systemName: DeckitIcon.symbols[Self.actionGlyph] ?? Self.actionGlyph)
                .font(.system(size: 14))
                .foregroundStyle(.tertiary)
                .frame(width: Self.glyphSide, height: Self.glyphSide)
                .read(role: "img", name: "Action")
        }
    }
}
