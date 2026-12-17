//
//  ShellTheme.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Combine
import Deck
import DeckitWire

// `shell.theme`, the look the shell tells and its changes, as a page's theme hears them. Every view a window of the
// mod shows reads it in its environment (`\.shellLook`), so a part draws the token of the current look. `onChange`
// hears each change after the views have it.
@MainActor
public final class ShellTheme: ObservableObject {
    // MARK: - Property
    @Published public private(set) var look = ShellLook.fallback
    private weak var handle: DeckitHandle?
    private var listeners: [Int: (ShellLook) -> Void] = [:]
    private var nextListener = 0

    // MARK: - Initializer
    init(_ handle: DeckitHandle?) {
        self.handle = handle
    }

    // MARK: - Lifecycle
    // Asks the shell for its look once, as a page asks as it starts, which also has it told each change.
    func setup() async {
        guard let answer = try? await handle?.ask(Channels.ShellTheme.setup, [:]) else { return }
        told(answer)
    }

    func heard(_ channel: String, _ body: JSONValue) {
        guard channel == Channels.ShellTheme.change.name else { return }
        told(body)
    }

    // The shell told `body`, `{ theme, fonts }`: a look other than the one before reaches the views and listeners.
    func told(_ body: JSONValue) {
        let next = ShellLook(told: body)
        guard next != look else { return }
        look = next
        for key in listeners.keys.sorted() { listeners[key]?(next) }
    }

    // What it heard, let go as the lifecycle ends.
    func end() {
        listeners = [:]
    }

    // MARK: - Public
    // `listener` hears each change of the look until the `Off` it gives is called or the lifecycle ends.
    @discardableResult
    public func onChange(_ listener: @escaping (ShellLook) -> Void) -> Off {
        let key = nextListener
        nextListener += 1
        listeners[key] = listener
        return Off { [weak self] in self?.listeners[key] = nil }
    }
}
