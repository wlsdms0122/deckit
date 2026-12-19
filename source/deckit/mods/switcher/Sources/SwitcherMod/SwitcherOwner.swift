//
//  SwitcherOwner.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

// The Switcher: serves `switcher/actions`, and runs its commands `show`, `toggle`, `next-app` and `previous-app`
// through its own exports. The main window and the apps row are made as it attaches.
final class SwitcherOwner: NativeMod {
    // MARK: - Property
    static let actions = "switcher/actions"

    private let given = SwitcherGiven()
    private var commands: Value?
    private var notifications: Value?
    private var screen: SwitcherScreen?
    private var press: SwitcherPress?

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        _ = deckit.dependencies.onConnect("deckit/commands") { [weak self] connected in
            self?.commands = connected
            return { [weak self] in self?.commands = nil }
        }
        _ = deckit.dependencies.onConnect("deckit/notifications") { [weak self] connected in
            self?.notifications = connected
            return { [weak self] in self?.notifications = nil }
        }
        deckit.exports.register(connect: { [weak self] _ in
            .object([
                "runCommand": .function(Function { [weak self] args in
                    try await self?.run(args.first?.string ?? "", CommandPress(args.count > 2 ? args[2] : nil))
                    return .null
                })
            ])
        })
        deckit.exports.register(
            Self.actions,
            connect: { [weak given] connection in given?.exports(for: connection) ?? .null },
            disconnect: { [weak given] connection in given?.leave(connection.credential.mod) }
        )
    }

    override func attach(_ shell: ShellHandle, _ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        let screen = SwitcherScreen(
            shell: shell,
            deckit: deckit,
            given: given,
            commands: { [weak self] in self?.commands },
            notifications: { [weak self] in self?.notifications }
        )
        self.screen = screen
        press = SwitcherPress(shell: shell) { [weak screen] in screen?.isOpen ?? false }
    }

    override func detach() async {
        screen?.putAway()
        screen = nil
        press?.end()
        press = nil
    }

    // MARK: - Private
    private func run(_ id: String, _ held: CommandPress) async throws {
        switch id {
        case "show":
            try await reached(screen).show()
        case "toggle":
            try await reached(screen).toggle()
        case "next-app", "previous-app":
            try await reached(press).press(back: id == "previous-app", released: held)
        default:
            throw DeckitError("Switcher has no command \(id)")
        }
    }

    private func reached<Part>(_ part: Part?) throws -> Part {
        guard let part else { throw DeckitError("Switcher has no window to open") }
        return part
    }
}
