//
//  Settings.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

// Where the app is set up, in Settings' window (`SettingsScreen`). It holds each system service it draws while it is
// connected, keeps the buttons each mod sets by `settings/buttons`, and its `show-settings-of` command opens the
// window on a mod's settings, failing where the mod has none.
final class Settings: NativeMod {
    // MARK: - Property
    private static let command = "show-settings-of"

    private let buttons = SettingsButtons()
    private let services = SettingsServices()
    // Its window, while it is attached.
    private var screen: SettingsScreen?
    private var offs: [Off] = []

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        deckit.exports.register(connect: { [unowned self] _ in
            .object([
                "runCommand": .function(Function { [unowned self] args in
                    try await run(
                        args.first?.string ?? "",
                        mod: args.dropFirst().first?.member("mod")?.string ?? ""
                    )
                    return .null
                })
            ])
        })
        deckit.exports.register(
            "settings/buttons",
            connect: { [unowned self] connection in
                let mod = connection.credential.mod
                return .object([
                    "setButtons": .function(Function { [unowned self] args in
                        await set(args.first ?? .null, of: mod)
                        return .null
                    })
                ])
            },
            disconnect: { [unowned self] connection in
                buttons.remove(of: connection.credential.mod)
            }
        )
    }

    override func attach(_ shell: ShellHandle, _ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        let screen = SettingsScreen(shell: shell, mods: deckit.mods, services: services)
        self.screen = screen
        screen.start()
        offs = SettingsService.allCases.map { service in
            deckit.dependencies.onConnect(service.interface) { [weak self] exports in
                self?.services.connect(service, exports)
                return { [weak self] in self?.services.disconnect(service) }
            }
        }
    }

    override func detach() async {
        offs.forEach { $0() }
        offs = []
        screen = nil
    }

    // Its window, opened as the app is opened with none open, as it launches too.
    override func open() {
        guard let screen else { return }
        Task { try? await screen.show() }
    }

    // MARK: - Private
    private func set(_ given: Value, of mod: String) {
        buttons.set(given, of: mod)
    }

    // The mods with settings are drawn by the Mod Settings section; none is drawn in this window yet.
    private func run(_ command: String, mod: String) async throws {
        guard command == Self.command else { throw SettingsError(message: "Settings has no command \(command)") }
        guard screen != nil else { throw SettingsError(message: "Settings has no window to open") }
        throw SettingsError(message: "\(mod) has no settings")
    }
}
