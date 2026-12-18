//
//  SettingsScreen.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// Settings' window while Settings is attached: opened or ordered front, each section drawn again as it appears and as
// the theme changes, a change of the fonts that did not apply told in a toast.
@MainActor
final class SettingsScreen {
    // MARK: - Property
    // The size text is in where none was chosen.
    private static let textSize = 14.0

    private let shell: ShellHandle
    private let board = SettingsBoard()
    private var themeOff: Off?

    // MARK: - Initializer
    init(shell: ShellHandle) {
        self.shell = shell
        board.onFonts = { [weak self] fonts in self?.set(fonts) }
    }

    // MARK: - Public
    func start() {
        themeOff = shell.theme.onChange { [weak self] _ in
            Task { @MainActor in self?.draw() }
        }
    }

    func show() async throws {
        let options = WindowOptions(
            name: "main",
            titleBar: "unified",
            content: .view(AnyView(SettingsView(board: board)))
        )
        _ = try await shell.windows.open(options)
        draw()
    }

    // MARK: - Private
    // The faces installed are read again, so a face installed since is offered.
    private func draw() {
        let look = shell.theme.look
        let families = (try? shell.fonts.installed().families) ?? []
        board.general = GeneralFonts(
            families: families,
            text: look.textFont,
            size: look.textSize ?? Self.textSize
        )
    }

    private func set(_ fonts: TextFonts) {
        board.general = GeneralFonts(
            families: board.general.families,
            text: fonts.text,
            size: fonts.size ?? Self.textSize
        )
        Task {
            do {
                let kept = try await shell.fonts.set(fonts)
                board.general = GeneralFonts(
                    families: board.general.families,
                    text: kept.text,
                    size: kept.size ?? Self.textSize
                )
            } catch {
                draw()
                board.toast = "Could not change the fonts: \(error.localizedDescription)"
            }
        }
    }
}
