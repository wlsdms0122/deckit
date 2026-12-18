//
//  Playground.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

final class Playground: NativeMod {
    // MARK: - Property
    private static let command = "show"

    // Its window, while it is attached.
    private var screen: PlaygroundScreen?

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
        screen = PlaygroundScreen(shell: shell)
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
        guard command == Self.command, let screen else { return }
        try await screen.show()
    }
}
