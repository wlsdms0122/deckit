//
//  ModsScreen.swift
//  ModsMod
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI
import DeckitKit

// Mods' window while Mods is attached: opened or ordered front by `show`, listing the shell's apps each time it
// appears and each time they change, the answer of a call that came late not drawn.
@MainActor
final class ModsScreen {
    // MARK: - Property
    private let shell: ShellHandle
    private let board = ModsBoard()
    // The last time the shell was asked.
    private var asked = 0

    // MARK: - Initializer
    init(shell: ShellHandle) {
        self.shell = shell
        board.onOpen = { [weak self] id in self?.open(id) }
        board.onRetry = { [weak self] in self?.draw() }
    }

    // MARK: - Public
    func start() async throws {
        try await shell.mods.onChange { [weak self] in self?.draw() }
    }

    func show() async throws {
        let options = WindowOptions(
            name: "main",
            titleBar: "unified",
            content: .view(AnyView(ModsView(board: board)))
        )
        _ = try await shell.windows.open(options)
        draw()
    }

    // MARK: - Private
    // The shell asked again, then shown.
    private func draw() {
        asked += 1
        let now = asked
        Task {
            do {
                let listed = try await shell.mods.list()
                guard now == asked else { return }
                board.listed = listed
                board.failure = nil
            } catch {
                guard now == asked else { return }
                board.failure = error.localizedDescription
            }
        }
    }

    private func open(_ id: String) {
        Task {
            do {
                try await shell.mods.open(id)
            } catch {
                board.toast = "Could not open it: \(error.localizedDescription)"
            }
        }
    }
}
