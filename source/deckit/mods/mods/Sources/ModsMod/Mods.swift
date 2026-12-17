//
//  Mods.swift
//  ModsMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import DeckitKit

// Every app mod, found by its name and keywords, in a grid in Mods' window (`ModsScreen`): a press on one opens it,
// and so does its menu. Its `show` command brings the window in front, opening it where it is closed.
final class Mods: NativeMod {
    // MARK: - Property
    private static let command = "show"

    // Its window, while it is attached.
    private var screen: ModsScreen?

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        deckit.exports.register(connect: { [unowned self] _ in
            .object([
                "runCommand": .function(Function { [unowned self] args in
                    try await run(args.first?.string ?? "")
                    return .null
                })
            ])
        })
    }

    override func attach(_ shell: ShellHandle, _ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        let screen = ModsScreen(shell: shell)
        self.screen = screen
        try await screen.start()
    }

    override func detach() async {
        screen = nil
    }

    // Its window, opened as the app is opened with none open, as it launches too.
    override func open() {
        guard let screen else { return }
        Task { try? await screen.show() }
    }

    // MARK: - Private
    private func run(_ command: String) async throws {
        guard command == Self.command else { throw ModsError(message: "Mods has no command \(command)") }
        guard let screen else { throw ModsError(message: "Mods has no window to open") }
        try await screen.show()
    }
}
