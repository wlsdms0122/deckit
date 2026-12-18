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
    // How long a card gone to by `show-settings-of` stays marked, as the web's.
    private static let markLength = Duration.milliseconds(1200)

    private let shell: ShellHandle
    private let mods: Mods
    private let services: SettingsServices
    private let buttons: SettingsButtons
    private let board = SettingsBoard()
    private var themeOff: Off?
    private var modsOff: Off?

    // MARK: - Initializer
    init(shell: ShellHandle, mods: Mods, services: SettingsServices, buttons: SettingsButtons) {
        self.shell = shell
        self.mods = mods
        self.services = services
        self.buttons = buttons
        board.keys = shell.keys
        board.onFonts = { [weak self] fonts in self?.set(fonts) }
        board.onKey = { [weak self] shortcut, keystroke in self?.set(shortcut, keystroke) }
        board.onReset = { [weak self] shortcut in self?.reset(shortcut) }
        board.onRestart = { [weak self] mod in self?.restart(mod) }
        board.onOpen = { [weak self] mod in self?.readUsage(of: mod) }
        board.files = shell.files
        board.onChoose = { [weak self] in self?.choose() }
        board.onDrop = { [weak self] folders in self?.plan(folders) }
        board.onInstall = { [weak self] install in self?.install(install) }
        board.onAskRemove = { [weak self] mod in self?.askRemove(mod) }
        board.onRemove = { [weak self] removal, erase in self?.remove(removal, erase: erase) }
        board.onModSetting = { [weak self] mod, key, value in self?.set(mod, key, value) }
        board.onModButton = { [weak self] mod, button in self?.run(button, of: mod) }
        board.onChooseScheme = { [weak self] scheme, value in self?.choose(scheme, value) }
        board.onPin = { [weak self] interface, id in self?.pin(interface, id) }
        board.onRelaunch = { [weak self] run in self?.ask(run) { id in try await mods.relaunch(id) } }
        board.onQuit = { [weak self] run in self?.ask(run) { id in try await mods.quit(id) } }
        buttons.onChange = { [weak self] in self?.drawModSettings() }
        services.onChange = { [weak self] service in
            if service == .keys { self?.drawKeys() }
            if service == .urls { self?.drawMods() }
            if service == .configuration { self?.drawModSettings() }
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

    // The window opened on the card of the mod `mod` in the Mod Settings section, marked for a moment; it fails where
    // the mod has no settings.
    func showSettingsOf(_ mod: String) async throws {
        await readModSettings()
        guard board.modSettings.contains(where: { group in group.id == mod }) else {
            throw SettingsError(message: "\(mod) has no settings")
        }
        try await show()
        board.current = SettingsSection.modSettings.rawValue
        board.markedMod = mod
        Task {
            try? await Task.sleep(for: Self.markLength)
            if board.markedMod == mod { board.markedMod = nil }
        }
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
        drawModSettings()
    }

    private func drawModSettings() {
        Task { await readModSettings() }
    }

    // Each mod's settings as `deckit/configuration` lists them and the buttons each mod set, read again.
    private func readModSettings() async {
        let fonts = (try? shell.fonts.installed()) ?? InstalledFonts(families: [], monospaced: [])
        let textSize = board.general.size
        do {
            let listed = try await configuration("list", [])
            let groups = ModSettingsGroup.groups(listed, fonts: fonts, textSize: textSize)
            let names = Dictionary(
                board.mods.map { row in (row.id, row.name) },
                uniquingKeysWith: { first, _ in first }
            )
            board.modSettings = ModSettingsGroup.groups(
                groups,
                buttons: await listButtons(),
                nameOf: { mod in names[mod] ?? mod }
            )
            board.modSettingsMessage = board.modSettings.isEmpty ? "No mod has settings." : ""
        } catch {
            board.modSettings = []
            board.modSettingsMessage = "Could not read the mod settings: \(error.localizedDescription)"
        }
    }

    // The buttons each mod set, by its id, as its `list()` answers them; a mod whose list fails has none.
    private func listButtons() async -> [String: [ModSetting]] {
        var listed: [String: [ModSetting]] = [:]
        for (mod, source) in buttons.byMod {
            guard case let .function(list)? = source.member("list"),
                  case let .array(given)? = try? await list.call([])
            else {
                listed[mod] = []
                continue
            }
            listed[mod] = given.enumerated().compactMap { index, button in ModSetting(button: button, at: index) }
        }
        return listed
    }

    // The setting `key` of the mod `mod` set to `value`, the settings read again after; a refusal said under its row
    // until the next change.
    private func set(_ mod: String, _ key: String, _ value: Value) {
        let answer = ModSettingAnswer.key(mod, key)
        board.modSettingAnswers[answer] = nil
        Task {
            do {
                _ = try await configuration("setOf", [.string(mod), .string(key), value])
            } catch {
                board.modSettingAnswers[answer] = ModSettingAnswer.refused(error.localizedDescription)
            }
            drawModSettings()
        }
    }

    // `button` of the mod `mod` run by the mod's `run`, what it answers said under its row.
    private func run(_ button: ModSetting, of mod: String) {
        let answer = ModSettingAnswer.key(mod, button.id)
        board.modSettingAnswers[answer] = nil
        Task {
            do {
                guard case let .function(run)? = buttons.byMod[mod]?.member("run") else {
                    let name = board.mods.first { row in row.id == mod }?.name ?? mod
                    throw SettingsError(message: "\(name) is not running")
                }
                let said = try await run.call([button.value]).string ?? ""
                board.modSettingAnswers[answer] = said.isEmpty ? nil : ModSettingAnswer(text: said, isFailed: false)
            } catch {
                let text = "Did not work: \(error.localizedDescription)"
                board.modSettingAnswers[answer] = ModSettingAnswer(text: text, isFailed: true)
            }
        }
    }

    // The mods listed again.
    private func drawMods() {
        Task {
            let list = try? await mods.list()
            let runs = try? await mods.runs()
            let interfaces = try? await mods.interfaces()
            let schemes = try? await urls("list", [])
            board.mods = ModRow.rows(list, runs: runs, interfaces: interfaces, schemes: schemes?.member("schemes"))
            board.schemes = SchemeCard.cards(schemes)
            board.interfaces = InterfaceCard.cards(interfaces)
            board.runs = ActivityRun.runs(list, runs: runs, interfaces: interfaces, refusals: board.runRefusals)
            board.backgrounds = ActivityBackground.backgrounds(list)
        }
    }

    // `asking` asked of `run`'s mod, the sections drawn again after; a refusal told on its row in the Activity section.
    private func ask(_ run: ActivityRun, _ asking: @escaping (String) async throws -> Value) {
        board.runRefusals[run.id] = nil
        Task {
            do {
                _ = try await asking(run.id)
            } catch {
                board.runRefusals[run.id] = error.localizedDescription
            }
            drawMods()
        }
    }

    // What opens `scheme` chosen by its card's menu `value`, the cards drawn again after; a refusal told on its card.
    private func choose(_ scheme: String, _ value: String) {
        board.schemeRefusals[scheme] = nil
        Task {
            do {
                _ = try await urls("choose", [.string(scheme), SchemeCard.choice(value)])
            } catch {
                board.schemeRefusals[scheme] = error.localizedDescription
            }
            drawMods()
        }
    }

    // `id` pinned as the owner of `interface`, `InterfaceCard.automatic` clearing the pin, the cards drawn again after;
    // a refusal told on its card.
    private func pin(_ interface: String, _ id: String) {
        board.interfaceRefusals[interface] = nil
        Task {
            do {
                _ = try await mods.pin(interface, id == InterfaceCard.automatic ? nil : id)
            } catch {
                board.interfaceRefusals[interface] = error.localizedDescription
            }
            drawMods()
        }
    }

    // `mod` restarted, a failure told in a toast.
    private func restart(_ mod: ModRow) {
        Task {
            do {
                _ = try await mods.relaunch(mod.id)
            } catch {
                board.fail("Could not restart \(mod.name): \(error.localizedDescription)")
            }
            drawMods()
        }
    }

    // The folders the person chooses, planned.
    private func choose() {
        Task {
            do {
                let folders = try await shell.files.chooseFolders(
                    multiple: true,
                    title: "Choose mod folders",
                    message: "Pick the folders that have manifest.toml in them"
                )
                plan(folders)
            } catch {
                board.fail("Could not choose folders: \(error.localizedDescription)")
            }
        }
    }

    // What `folders` would install: the unmet said over the list, the refused told, the others installed once the
    // person agrees to what is asked.
    private func plan(_ folders: [String]) {
        guard !folders.isEmpty else { return }
        Task {
            let install = ModInstall(await ModInstall.plans(folders) { folder in
                try await packages("install", [.string(folder), .object(["dryRun": .bool(true)])])
            })
            let names = Dictionary(board.mods.map { mod in (mod.id, mod.name) }) { first, _ in first }
            board.unmet = install.unmetText { id in names[id] ?? id }
            guard !install.installing.isEmpty else {
                if !install.refused.isEmpty { board.fail(install.refusedText()) }
                return
            }
            guard let question = install.question else { return self.install(install) }
            board.installing = install
            board.question = question
        }
    }

    // The mods of `install` installed one after another, what failed and what was refused told.
    private func install(_ install: ModInstall) {
        Task {
            var failed: [String] = []
            for plan in install.installing {
                do {
                    _ = try await packages("install", [.string(plan.folder)])
                } catch {
                    failed.append("Could not install \(plan.name): \(error.localizedDescription)")
                }
            }
            let told = ([install.refusedText()] + failed).filter { text in !text.isEmpty }
            if !told.isEmpty { board.fail(told.joined(separator: " ")) }
            drawMods()
        }
    }

    // What is asked before `mod` is removed, with what it stores; a failure to read that said on its row.
    private func askRemove(_ mod: ModRow) {
        Task {
            do {
                let usage = ModUsage(try await mods.usage(mod.id))
                board.removal = ModRemoval(id: mod.id, name: mod.name, usage: usage)
            } catch {
                board.fail("Could not tell what \(mod.name) stores: \(error.localizedDescription)")
            }
        }
    }

    // The mod of `removal` removed, with what it stored where `erase`.
    private func remove(_ removal: ModRemoval, erase: Bool) {
        Task {
            do {
                let answer = try await mods.remove(removal.id, erase: erase)
                board.fail(ModRemoval.removed(removal.name, erased: answer.member("erased") == .bool(true)))
            } catch {
                board.fail("Could not remove \(removal.name): \(error.localizedDescription)")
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
                board.fail("Could not change \(shortcut.title): \(error.localizedDescription)")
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

    // The function `name` of `deckit/configuration` called with `args`; it fails where it is not connected.
    private func configuration(_ name: String, _ args: [Value]) async throws -> Value {
        guard case let .function(function)? = services.exports(of: .configuration)?.member(name) else {
            throw SettingsError(message: "The Configuration mod is not running")
        }
        return try await function.call(args)
    }

    // The function `name` of `deckit/packages` called with `args`, as the web's installs go; it fails where it is not
    // connected.
    private func packages(_ name: String, _ args: [Value]) async throws -> Value {
        guard case let .function(function)? = services.exports(of: .packages)?.member(name) else {
            throw SettingsError(message: "\(SettingsService.packages.interface) is not connected")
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
                board.fail("Could not change the fonts: \(error.localizedDescription)")
            }
        }
    }
}
