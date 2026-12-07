//
//  Notifications.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// A notification of the machine's, shown and its press heard: what is shown, when and for whom is the mod's that asks.
// Answers whether the machine took it; one the machine says it did not show is logged, and answered false. A press
// is told to the page that asked, with the id it gave.
@MainActor
public final class Notifications {
    // MARK: - Property
    // MARK: - Initializer
    public init(passage: Passage, machine: any MachineNotifications, log: Log) {
        passage.declare([Channels.DeckitNotification.show, Channels.DeckitNotification.pressed])
        passage.answer(Channels.DeckitNotification.show) { [weak passage] payload, page in
            let id = payload["id"] ?? .null
            let notification = MachineNotification(
                title: payload["title"]?.text ?? "",
                body: payload["body"]?.text ?? "",
                silent: payload["silent"] == .bool(true)
            )
            do {
                return .bool(try await machine.show(notification) { [weak passage, weak page] in
                    guard let page else { return }
                    passage?.tell(page, on: Channels.DeckitNotification.pressed, .object(["id": id]))
                })
            } catch {
                log.warn("a notification was not shown: \(error)")
                return .bool(false)
            }
        }
    }

    // MARK: - Public
    // MARK: - Private
}
