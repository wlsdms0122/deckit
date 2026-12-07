//
//  Notifications.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// `notifications`: `show` is a request, refused INVALID_ARGUMENT where the title and the body are both empty, and as
// the app refuses it. A press is heard once, until the lifecycle ends.
@MainActor
public final class Notifications {
    // MARK: - Property
    private unowned let handle: DeckitHandle
    private var shown: [String: Shown] = [:]
    private var sequence = 0

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Public
    public func show(title: String = "", body: String = "", silent: Bool = false) async throws -> Shown {
        guard !title.isEmpty || !body.isEmpty else {
            throw DeckitError.call(
                "INVALID_ARGUMENT",
                "notifications.show: notification.title and notification.body are both empty"
            )
        }
        sequence += 1
        let id = "notification-\(sequence)"
        let took = try await handle.ask(Channels.DeckitNotification.show, [
            "id": .string(id), "title": .string(title), "body": .string(body), "silent": .bool(silent)
        ])
        let shown = Shown(shown: took == .bool(true))
        if shown.shown { self.shown[id] = shown }

        return shown
    }

    // MARK: - Internal
    func pressed(_ id: String) {
        shown.removeValue(forKey: id)?.press()
    }

    func cut() {
        shown = [:]
    }

    // MARK: - Private
}

// A notification `show` answered: whether the machine took it, and what hears its press.
@MainActor
public final class Shown {
    // MARK: - Property
    public let shown: Bool
    private var listeners: [Int: @MainActor () -> Void] = [:]
    private var next = 0

    // MARK: - Initializer
    init(shown: Bool) {
        self.shown = shown
    }

    // MARK: - Public
    public func onPress(_ listener: @escaping @MainActor () -> Void) -> Off {
        next += 1
        let id = next
        listeners[id] = listener
        return Off { [weak self] in self?.listeners[id] = nil }
    }

    // MARK: - Internal
    func press() {
        let heard = listeners.values
        listeners = [:]
        for listener in heard {
            listener()
        }
    }

    // MARK: - Private
}
