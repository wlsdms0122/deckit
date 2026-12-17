//
//  StatusBarOwner.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

// The owner of status-bar/items: `start` holds the items from the start, on screen or not, so a mod gives its item
// from any lifecycle of its own; `attach` stands the capsule, whose press runs an item's command through
// deckit/commands.
final class StatusBarOwner: NativeMod {
    // MARK: - Property
    private var items: StatusBarItems?
    private var screen: StatusBarScreen?
    private var commands: Value?

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        let items = StatusBarItems(deckit: deckit)
        self.items = items
        _ = deckit.dependencies.onConnect(StatusBarModel.commands) { [weak self] connected in
            self?.commands = connected
            return { [weak self] in self?.commands = nil }
        }
        await items.start()
        deckit.exports.register(
            StatusBarModel.interface,
            connect: { [weak items] connection in items?.exports(for: connection) ?? .null },
            disconnect: { [weak items] connection in items?.leave(connection.credential.mod) }
        )
    }

    override func attach(_ shell: ShellHandle, _ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        guard let items else { return }
        let screen = StatusBarScreen(shell: shell, items: items, commands: { [weak self] in self?.commands })
        self.screen = screen
        screen.start()
    }

    override func detach() async {
        screen?.end()
        screen = nil
    }

    override func stop() async {
        items?.end()
        items = nil
    }
}
