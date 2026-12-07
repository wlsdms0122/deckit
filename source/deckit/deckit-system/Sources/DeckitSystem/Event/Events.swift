//
//  Events.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// Events, as the core routes them: the core names an event after the mod that sent it and says which runs hear it, and
// what it carries goes from page to page through here. The core's own events come as the effect `deliver`, and carry
// nothing. An event goes only from a run that is launching or running; one the core refuses is refused to its sender.
@MainActor
public final class Events {
    // MARK: - Property
    private let core: Core
    private let passage: Passage
    private let identity: Identity
    private let log: Log

    // MARK: - Initializer
    public init(core: Core, passage: Passage, identity: Identity, runner: Runner, log: Log) {
        self.core = core
        self.passage = passage
        self.identity = identity
        self.log = log
        passage.declare([Channels.DeckitEvent.emit, Channels.DeckitEvent.event, Channels.DeckitEvent.listen])
        listen()
        runner.handleEffects { [weak self] answer in
            guard case let .deliver(delivery) = answer.effect else { return }
            self?.deliver(delivery, args: [])
        }
    }

    // MARK: - Public
    // MARK: - Private
    // The event goes with `args` to the page of each run that listens to it and has one.
    private func deliver(_ delivery: EventDelivery, args: [JSONValue]) {
        for listener in delivery.listeners {
            guard let page = identity.page(of: listener) else { continue }
            passage.tell(page, on: Channels.DeckitEvent.event, .object([
                "name": .string(delivery.name),
                "args": .array(args)
            ]))
        }
    }

    private func listen() {
        passage.hear(Channels.DeckitEvent.listen) { [weak self] payload, page in
            guard let self, let mod = identity.mod(of: page)?.id else { return }
            let run = Int(payload["run"]?.number ?? 0)
            let names = payload["names"]?.items?.compactMap(\.text) ?? []
            let (core, log) = (core, log)
            Task {
                do {
                    try await core.listen(mod, run: run, names: names)
                } catch {
                    log.error("\(mod): the events it listens to were not taken: \(error)")
                }
            }
        }
        passage.answer(Channels.DeckitEvent.emit) { [weak self] payload, page in
            guard let self else { return .bool(false) }
            let mod = try identity.mod(from: page).id
            let (run, name) = (Int(payload["run"]?.number ?? 0), payload["name"]?.text ?? "")
            deliver(try await core.emit(name, from: mod, run: run), args: payload["args"]?.items ?? [])

            return .bool(true)
        }
    }
}
