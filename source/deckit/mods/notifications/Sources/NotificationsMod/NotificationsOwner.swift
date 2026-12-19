//
//  NotificationsOwner.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

// The owner of deckit/notifications: `start` takes what mods post, keeps it and shows it, as the system's while the
// app is not in front, and keeps the mod's item in the status bar; `attach` draws each as a toast too and opens the
// center, the list of recent ones, under the item.
final class NotificationsOwner: NativeMod {
    // MARK: - Property
    private var center: NotificationsCenter?
    // deckit/commands and the status bar's exports, while each is connected.
    private var commands: Value?
    private var bar: Value?
    private var ids: [String] = []
    private var isRinging = false
    private var ring: Task<Void, Never>?
    private var told: Task<Void, Never>?
    private var off: () -> Void = {}
    private var screen: NotificationsScreen?

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        let center = NotificationsCenter(deckit: deckit, commands: { [weak self] in self?.commands })
        self.center = center
        _ = deckit.dependencies.onConnect(NotificationsModel.commands) { [weak self] connected in
            self?.commands = connected
            return { [weak self] in self?.commands = nil }
        }
        await center.load()
        ids = center.kept.map(\.id)
        off = center.onChange { [weak self] in self?.changed() }
        _ = deckit.dependencies.onConnect(NotificationsModel.bar) { [weak self] connected in
            self?.bar = connected
            self?.tell()
            return { [weak self] in self?.bar = nil }
        }
        deckit.exports.register(NotificationsModel.interface, connect: { [weak center] connection in
            center?.exports(for: connection) ?? .null
        })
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
        guard let center else { return }
        let screen = NotificationsScreen(shell: shell, center: center)
        self.screen = screen
        await screen.start()
    }

    override func detach() async {
        screen?.end()
        screen = nil
    }

    override func stop() async {
        off()
        ring?.cancel()
        bar = nil
    }

    // MARK: - Private
    private func run(_ command: String) async throws {
        guard command == "toggle" || command == "show" else {
            throw NotificationsError(message: "Notifications has no command \(command)")
        }
        guard let screen else { throw NotificationsError(message: "Notifications has no window to open") }
        if command == "toggle" {
            try await screen.toggle()
        } else {
            try await screen.showList()
        }
    }

    private func changed() {
        let now = center?.kept.map(\.id) ?? []
        if NotificationsModel.arrived(before: ids, now: now) { rings() }
        ids = now
        tell()
    }

    private func rings() {
        isRinging = true
        ring?.cancel()
        ring = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(NotificationsModel.rings))
            guard !Task.isCancelled else { return }
            self?.isRinging = false
            self?.tell()
        }
    }

    // The bar holds the record's count and the tone, each call after the one before.
    private func tell() {
        guard let bar else { return }
        let item = NotificationsModel.item(count: ids.count, rings: isRinging)
        let before = told
        told = Task {
            await before?.value
            do {
                guard case let .function(set)? = bar.member("set") else {
                    throw NotificationsError(message: "the status bar has no set")
                }
                _ = try await set.call([item.value])
            } catch {
                FileHandle.standardError.write(Data("[notifications] the item is not set: \(error)\n".utf8))
            }
        }
    }
}
