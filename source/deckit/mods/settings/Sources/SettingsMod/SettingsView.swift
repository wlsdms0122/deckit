//
//  SettingsView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// Settings' window, as the web's: the table of contents beside the sections under the title bar, and a toast.
struct SettingsView: View {
    // MARK: - Property
    @ObservedObject var board: SettingsBoard

    var body: some View {
        VStack(spacing: 0) {
            DeckitTitleBar("Settings") {
                EmptyView()
            }
            DeckitContents(
                sections: SettingsSection.allCases.map(\.contents),
                current: $board.current
            ) { section in
                detail(SettingsSection(rawValue: section.id) ?? .general)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let toast = board.toast {
                DeckitToast(toast, kind: .failure) { board.toast = nil }
                    .padding(16)
            }
        }
    }

    // MARK: - Private
    @ViewBuilder
    private func detail(_ section: SettingsSection) -> some View {
        switch section {
        case .general:
            GeneralSectionView(board: board)
        case .keyboard:
            KeyboardSectionView(board: board)
        case .mods:
            ModsSectionView(board: board)
        case .modSettings:
            ModSettingsSectionView(board: board)
        case .urlSchemes:
            SchemesSectionView(board: board)
        case .interfaces:
            InterfacesSectionView(board: board)
        default:
            DeckitSection(section.title) {
                DeckitText("This section is not drawn in this window yet.")
                    .opacity(0.6)
            }
        }
    }
}
