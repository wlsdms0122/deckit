//
//  Requests.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// The requests one mod makes of another as deckit relays them: a call on a connection, a mod reached by its id, and a
// launch or relaunch a mod with deckit.mods asks for. What listens is told each before it goes on to the mod asked.
@MainActor
public final class Requests {
    // MARK: - Property
    private var listeners: [Int: @MainActor (ModRequest) -> Void] = [:]
    private var sequence = 0

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    public func tell(from: String, to: String) {
        let request = ModRequest(from: from, to: to)
        for (_, listener) in listeners.sorted(by: { one, other in one.key < other.key }) { listener(request) }
    }

    // `listener` told each request from now on; answers its off.
    public func onRequest(_ listener: @escaping @MainActor (ModRequest) -> Void) -> @MainActor () -> Void {
        sequence += 1
        let id = sequence
        listeners[id] = listener

        return { [weak self] in self?.listeners[id] = nil }
    }

    // MARK: - Private
}
