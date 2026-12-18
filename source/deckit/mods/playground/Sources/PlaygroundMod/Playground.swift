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
    // The web engine its page is shown by, none where the app puts no web engine on deckit.
    private var web: WebHandle?

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        web = frameworks.web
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
        screen = PlaygroundScreen(shell: shell, web: web)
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
