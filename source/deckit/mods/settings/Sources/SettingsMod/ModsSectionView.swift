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
    // Files are held over the section.
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                DeckitText(Self.description)
                    .opacity(0.7)
                Spacer(minLength: 8)
                DeckitButton("Install Mod…") { board.onChoose() }
            }
            .padding(.horizontal, 4)
            if !board.unmet.isEmpty {
                HStack(spacing: 8) {
                    DeckitText(board.unmet)
                    DeckitButton(ModInstall.chooseAgain) { board.onChoose() }
                }
                .padding(.horizontal, 4)
                .read(role: "alert", name: "")
            }
            DeckitSection("Mods") {
                ForEach(board.mods) { mod in
                    line(mod)
                }
            }
        }
        .overlay {
            // Over the whole section, its words at its head, where a drag comes in and a long list leaves them shown.
            if isTargeted {
                DeckitText("Drop to install mods")
                    .padding(.top, 24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(.regularMaterial)
            }
        }
        .modifier(ModsDrop(files: board.files, isTargeted: $isTargeted, dropped: board.onDrop))
        .alert(
            board.removal?.title ?? "",
            isPresented: Binding(get: { board.removal != nil }, set: { shown in if !shown { board.removal = nil } }),
            presenting: board.removal
        ) { removal in
            Button("Remove", role: .destructive) { board.onRemove(removal, false) }
            if removal.hasData {
                Button("Remove with data") { board.onRemove(removal, true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { removal in
            Text(removal.message.joined(separator: " "))
        }
        .sheet(item: $board.question) { question in
            ModInstallQuestionView(question: question, mods: board.mods) { agreed in
                if agreed, let install = board.installing { board.onInstall(install) }
                board.installing = nil
                board.question = nil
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
                if mod.isInstalled {
                    DeckitIconButton(
                        symbol: "xmark",
                        title: "Remove this mod",
                        size: .small,
                        muted: true
                    ) {
                        board.onAskRemove(mod)
                    }
                }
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
                DeckitSelectableText(mod.failure)
                    .foregroundStyle(.red)
            }
            if !mod.usesNote.isEmpty {
                DeckitSelectableText(mod.usesNote)
                    .opacity(0.6)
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
