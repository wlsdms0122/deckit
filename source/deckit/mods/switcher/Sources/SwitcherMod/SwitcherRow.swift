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
// attention. A row inside a list an action opened shows only the icon it gives. The tone colours the glyph. A picked
// action's row ends with its run's status: a spinner while it runs, then a check or a cross, and with the number ⌘
// takes it by, if any, while Command is held, read as its text.
struct SwitcherRow: View {
    // MARK: - Property
    static let actionGlyph = "play"
    static let glyphSide = 20.0
    static let leadRadius = 10.0
    // The room before a run's status past the row's spacing, as `.switcher-status` sets it apart.
    static let markGap = 2.0
    // The room before the number ⌘ takes the row by past the row's spacing, and its size, as `.switcher-number` sets
    // them.
    static let numberGap = 2.0
    static let numberSize = 11.0

    let item: SwitcherItem
    // The app icon of the action's mod, for a Now row that gives no icon.
    let modIcon: String
    let status: SwitcherStatus?
    // The number ⌘ takes the row by, shown while Command is held, nil while it is not or for a row no number takes.
    let number: Int?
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
            mark
            if let number {
                Text("⌘\(number)")
                    .font(.system(size: Self.numberSize).monospacedDigit())
                    .foregroundStyle(look.token.muted.color)
                    .padding(.leading, Self.numberGap)
                    .read(role: "text", name: "⌘\(number)")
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
            mark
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
    private var mark: some View {
        switch status {
        case .running:
            DeckitSpinner(size: 12)
                .foregroundStyle(look.token.muted.color)
                .padding(.leading, Self.markGap)
                .read(role: "img", name: SwitcherStatus.running.rawValue)

        case .done:
            markIcon("check", status: .done, colour: look.token.okInk)

        case .failed:
            markIcon("x", status: .failed, colour: look.token.alertInk)

        case nil:
            EmptyView()
        }
    }

    private func markIcon(_ name: String, status: SwitcherStatus, colour: TokenColour) -> some View {
        Image(systemName: DeckitIcon.symbols[name] ?? name)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(colour.color)
            .padding(.leading, Self.markGap)
            .read(role: "img", name: status.rawValue)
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
        } else if let action, item.place == .listed || item.place == .recent, action.isRunnable {
            Image(systemName: DeckitIcon.symbols[Self.actionGlyph] ?? Self.actionGlyph)
                .font(.system(size: 14))
                .foregroundStyle(.tertiary)
                .frame(width: Self.glyphSide, height: Self.glyphSide)
                .read(role: "img", name: "Action")
        }
    }
}
