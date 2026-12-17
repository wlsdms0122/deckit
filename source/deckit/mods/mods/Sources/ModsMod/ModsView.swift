//
//  ModsView.swift
//  ModsMod
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI
import DeckitKit

// Mods' window: its title bar with the search field, the grid of the mods found, each opened by a press or by its
// menu, the empty state where none is found, the notice where they could not be listed and the toast of a mod that
// did not open.
struct ModsView: View {
    // MARK: - Property
    private static let columns = [GridItem(.adaptive(minimum: 104), spacing: 8)]

    @Bindable var board: ModsBoard

    var body: some View {
        VStack(spacing: 0) {
            DeckitTitleBar("Mods") {
                DeckitField(
                    text: $board.query,
                    placeholder: "Search",
                    clearable: true,
                    glyph: { Image(systemName: "magnifyingglass") },
                    submit: { _ in board.openFirst() }
                )
                .frame(minWidth: 160, maxWidth: 320)
            }
            ScrollView(.vertical) {
                content
                    .padding(.horizontal, 14)
                    .padding(.top, 4)
                    .padding(.bottom, 16)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let toast = board.toast {
                DeckitToast(toast, kind: .failure) { board.toast = nil }
                    .padding(16)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let failure = board.failure {
            DeckitNotice(
                "Could not list the mods.",
                details: failure,
                action: PartAction("Try Again") { board.retry() }
            )
        } else {
            let shown = board.shown
            if shown.isEmpty {
                empty
            } else {
                LazyVGrid(columns: Self.columns, spacing: 16) {
                    ForEach(shown, id: \.id) { mod in cell(mod) }
                }
                .read(role: "list", name: "Mods")
            }
        }
    }

    private var empty: some View {
        let query = board.query.trimmingCharacters(in: .whitespaces)
        return DeckitEmptyState(
            title: query.isEmpty ? "No mods to open" : "No mod named \u{201C}\(board.query)\u{201D}",
            hint: query.isEmpty ? "Install a mod in Settings." : "Install more in Settings.",
            icon: { Image(systemName: "magnifyingglass") },
            actions: {
                DeckitButton("Open Settings", size: .small, variant: .primary) { board.open("settings") }
            }
        )
        .padding(.vertical, 24)
    }

    // MARK: - Private
    private func cell(_ mod: ShellApp) -> some View {
        Button {
            board.open(mod.id)
        } label: {
            VStack(spacing: 8) {
                DeckitAppIcon(mod.icon, size: .grid)
                Text(mod.name)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(mod.name)
        .read(role: "button", name: mod.name)
        .deckitContextMenu { [MenuItem("Open") { board.open(mod.id) }] }
        .read(role: "listitem", name: "")
    }
}
