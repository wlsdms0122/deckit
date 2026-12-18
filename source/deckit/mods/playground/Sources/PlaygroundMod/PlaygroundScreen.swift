//
//  PlaygroundScreen.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

@MainActor
final class PlaygroundScreen {
    // MARK: - Property
    private let shell: ShellHandle
    private let board: PlaygroundBoard

    // MARK: - Initializer
    init(shell: ShellHandle) {
        self.shell = shell
        board = PlaygroundBoard(keys: shell.keys, files: shell.files)
    }

    // MARK: - Public
    func show() async throws {
        let options = WindowOptions(
            name: "main",
            titleBar: "unified",
            content: .view(AnyView(PlaygroundView(board: board)))
        )
        _ = try await shell.windows.open(options)
    }
}
