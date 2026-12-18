//
//  ModsSectionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The Mods section, as the web's list: what it is for, then each mod a line of its name, what it is doing where it
// does not run, its version, a button to restart it where it runs and one to open it, what is wrong with it under, and
// its details where it is open; a row reads as a group of the mod's name.
struct ModsSectionView: View {
    // MARK: - Property
    static let description = "Install a mod from its folder, picked or dropped here, or remove one you no longer "
        + "need. Open a row to see what it adds, what it needs and where its files are."

    @ObservedObject var board: SettingsBoard

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DeckitText(Self.description)
                .opacity(0.7)
                .padding(.horizontal, 4)
            DeckitSection("Mods") {
                ForEach(board.mods) { mod in
                    line(mod)
                }
            }
        }
    }

    // MARK: - Private
    private func line(_ mod: ModRow) -> some View {
        let isOpen = board.opened.contains(mod.id)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                DeckitText(mod.name)
                    .lineLimit(1)
                if !mod.note.isEmpty {
                    DeckitText(mod.note)
                        .opacity(0.6)
                }
                Spacer(minLength: 8)
                DeckitText(mod.version)
                    .opacity(mod.version == ModRow.noVersion ? 0.6 : 1)
                DeckitIconButton(
                    symbol: "arrow.clockwise",
                    title: "Restart this mod",
                    size: .small,
                    muted: true
                ) {
                    board.onRestart(mod)
                }
                .opacity(mod.isRunning ? 1 : 0)
                .disabled(!mod.isRunning)
                DeckitIconButton(
                    symbol: isOpen ? "chevron.down" : "chevron.right",
                    title: isOpen ? "Hide details" : "Show details",
                    size: .small,
                    muted: true
                ) {
                    board.opened.formSymmetricDifference([mod.id])
                    if board.opened.contains(mod.id) { board.onOpen(mod) }
                }
            }
            .frame(minHeight: 30)
            if !mod.failure.isEmpty {
                DeckitText(mod.failure)
                    .foregroundStyle(.red)
            }
            if isOpen {
                ModDetailsView(
                    details: mod.details,
                    keys: board.keyboard.shortcuts.filter { shortcut in shortcut.mod?.id == mod.id },
                    usage: board.usages[mod.id]
                )
            }
        }
        .padding(.horizontal, 8)
        .read(role: "group", name: mod.name)
    }
}
