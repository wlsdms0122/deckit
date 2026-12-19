//
//  ShellHandle.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import Deck
import DeckitWire

// `shell`, what a native mod's attach is handed where the app stacks the shell over deckit: its windows, seats and
// theme, its apps and its spaces, its own keys, fonts and files, and whether the app is in front.
@MainActor
public final class ShellHandle {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    public let windows: ShellWindows
    public let seats: ShellSeats
    public let theme: ShellTheme
    public let mods: ShellApps
    public let spaces: ShellSpaces
    public let keys: ShellKeys
    public let fonts: ShellFonts
    public let files: ShellFiles
    public let web: ShellWeb

    // MARK: - Initializer
    init(_ handle: DeckitHandle, carrier: (any SurfaceCarrier)?) {
        self.handle = handle
        let theme = ShellTheme(handle)
        self.theme = theme
        windows = ShellWindows(handle, carrier: carrier, theme: theme)
        seats = ShellSeats(handle)
        mods = ShellApps(handle)
        spaces = ShellSpaces(handle)
        keys = ShellKeys(handle)
        fonts = ShellFonts(handle)
        files = ShellFiles(handle)
        web = ShellWeb(handle)
        web.onPressed = { [windows] window in windows.pagePressed(window) }
    }

    // MARK: - Lifecycle
    func heard(_ channel: String, _ body: JSONValue) {
        windows.heard(channel, body)
        theme.heard(channel, body)
        keys.heard(channel, body)
        web.heard(channel, body)
    }

    func asked(_ channel: String, _ body: JSONValue) -> JSONValue? {
        windows.asked(channel, body) ?? seats.asked(channel, body) ?? mods.asked(channel, body)
            ?? spaces.asked(channel, body)
    }

    // What it opened, closed as the lifecycle ends.
    func end() {
        windows.closeAll()
        seats.end()
        mods.end()
        spaces.end()
        theme.end()
        keys.end()
        web.end()
    }

    // MARK: - Public
    // Whether the app is in front, as `shell.active` answers: one of its windows has the keyboard.
    public func active() async throws -> Bool {
        let answer = try await handle.ask(Channels.ShellKey.active, [:])
        guard case let .bool(active) = answer else { return false }
        return active
    }
}
