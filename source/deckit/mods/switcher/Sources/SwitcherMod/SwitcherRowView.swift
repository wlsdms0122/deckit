//
//  SwitcherRowView.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The apps row shown while the chord to the next app is held: each app open, the picked one marked, nine at most in
// view, the rest scrolled to. It holds the keyboard of its window: Escape puts it away.
struct SwitcherRowView: View {
    // MARK: - Property
    static let cell = 72.0
    static let spacing = 4.0
    static let inset = 8.0
    static let most = 9

    @ObservedObject var board: SwitcherRowBoard
    @FocusState private var isFocused: Bool

    // MARK: - Public
    var body: some View {
        DeckitModal(name: "Apps") {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Self.spacing) {
                        ForEach(Array(board.apps.enumerated()), id: \.element.id) { index, app in
                            cell(index, app)
                        }
                    }
                    .padding(Self.inset)
                }
                .onChange(of: board.at) { _, at in
                    proxy.scrollTo(at)
                }
            }
        }
        .focusable(interactions: .edit)
        .focused($isFocused)
        .focusEffectDisabled()
        .onAppear { isFocused = true }
        .onKeyPress(.escape) {
            board.onCancel()
            return .handled
        }
    }

    // The window's width that shows `count` apps, nine at most, and the room around them.
    static func width(_ count: Int) -> Double {
        let shown = Double(min(count, most))
        return shown * cell + max(shown - 1, 0) * spacing + inset * 2
    }

    // MARK: - Private
    private func cell(_ index: Int, _ app: ShellApp) -> some View {
        Button {
            board.onChoose(index)
        } label: {
            DeckitAppIcon(app.icon, size: .grid, alt: app.name)
                .padding(Self.inset)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(index == board.at ? Color.primary.opacity(0.15) : .clear)
                )
        }
        .buttonStyle(.plain)
        .id(index)
        .read(role: "option", name: app.name, states: index == board.at ? ["selected"] : [])
        .onHover { inside in
            if inside { board.onPoint(index) }
        }
    }
}
