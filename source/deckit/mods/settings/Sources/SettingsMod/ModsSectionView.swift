//
//  ModsSectionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The Mods section, as the web's list: what it is for, then each mod a line of its name, what it is doing where it
// does not run, its version and a button to restart it where it runs, what is wrong with it under; a row reads as a
// group of the mod's name.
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
        VStack(alignment: .leading, spacing: 2) {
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
            }
            .frame(minHeight: 30)
            if !mod.failure.isEmpty {
                DeckitText(mod.failure)
                    .foregroundStyle(.red)
            }
        }
        .padding(.horizontal, 8)
        .read(role: "group", name: mod.name)
    }
}
