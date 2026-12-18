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
    private let mods: Mods
    private let services: SettingsServices
    private let board = SettingsBoard()
    private var themeOff: Off?
    private var modsOff: Off?

    // MARK: - Initializer
    init(shell: ShellHandle, mods: Mods, services: SettingsServices) {
        self.shell = shell
        self.mods = mods
        self.services = services
        board.keys = shell.keys
        board.onFonts = { [weak self] fonts in self?.set(fonts) }
        board.onKey = { [weak self] shortcut, keystroke in self?.set(shortcut, keystroke) }
        board.onReset = { [weak self] shortcut in self?.reset(shortcut) }
        board.onRestart = { [weak self] mod in self?.restart(mod) }
        board.onOpen = { [weak self] mod in self?.readUsage(of: mod) }
        services.onChange = { [weak self] service in
            if service == .keys { self?.drawKeys() }
            if service == .urls { self?.drawMods() }
        }
    }

    // MARK: - Public
    func start() {
        themeOff = shell.theme.onChange { [weak self] _ in
            Task { @MainActor in self?.draw() }
        }
        modsOff = try? mods.onChange { [weak self] in self?.drawMods() }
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
        drawKeys()
        drawMods()
    }

    // The mods listed again.
    private func drawMods() {
        Task {
            let list = try? await mods.list()
            let runs = try? await mods.runs()
            board.mods = ModRow.rows(
                list,
                runs: runs,
                interfaces: try? await mods.interfaces(),
                schemes: (try? await urls("list", []))?.member("schemes")
            )
        }
    }

    // `mod` restarted, a failure told in a toast.
    private func restart(_ mod: ModRow) {
        Task {
            do {
                _ = try await mods.relaunch(mod.id)
            } catch {
                board.toast = "Could not restart \(mod.name): \(error.localizedDescription)"
            }
            drawMods()
        }
    }

    // What `mod` has where deck keeps it, read again as its row opens: it walks the mod's folders, and most rows are
    // never opened.
    private func readUsage(of mod: ModRow) {
        Task {
            guard let usage = try? await mods.usage(mod.id) else { return }
            board.usages[mod.id] = ModUsage(usage)
        }
    }

    // The app's keys and the keymap's, read again.
    private func drawKeys() {
        Task {
            let own = (try? await shell.keys.list()) ?? []
            let listed = try? await keymap("list", [])
            board.keyboard = KeyboardKeys(own: own, listed: listed)
        }
    }

    private func set(_ shortcut: KeyboardShortcut, _ keystroke: Keystroke?) {
        change(shortcut) { [shell] in
            guard let mod = shortcut.mod else {
                _ = try await shell.keys.set(shortcut.command, keystroke)
                return
            }
            _ = try await self.keymap(
                "set",
                [.string(mod.id), .string(shortcut.command), KeyboardKeys.value(keystroke)]
            )
        }
    }

    private func reset(_ shortcut: KeyboardShortcut) {
        change(shortcut) { [shell] in
            guard let mod = shortcut.mod else {
                _ = try await shell.keys.reset(shortcut.command)
                return
            }
            _ = try await self.keymap("reset", [.string(mod.id), .string(shortcut.command)])
        }
    }

    // `changing` done, the keys drawn again after, a failure told in a toast.
    private func change(_ shortcut: KeyboardShortcut, _ changing: @escaping () async throws -> Void) {
        Task {
            do {
                try await changing()
            } catch {
                board.toast = "Could not change \(shortcut.title): \(error.localizedDescription)"
            }
            drawKeys()
        }
    }

    // The function `name` of `deckit/urls` called with `args`; it fails where it is not connected.
    private func urls(_ name: String, _ args: [Value]) async throws -> Value {
        guard case let .function(function)? = services.exports(of: .urls)?.member(name) else {
            throw SettingsError(message: "The URLs mod is not running")
        }
        return try await function.call(args)
    }

    // The keymap's function `name` called with `args`; it fails where the keymap is not running.
    private func keymap(_ name: String, _ args: [Value]) async throws -> Value {
        guard case let .function(function)? = services.exports(of: .keys)?.member(name) else {
            throw SettingsError(message: "The keymap is not running")
        }
        return try await function.call(args)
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
