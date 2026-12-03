//
//  EffectAnswer+Line.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitSystem

extension EffectAnswer {
    // MARK: - Property
    // The effect in one line, as a test compares it.
    var line: String {
        switch effect {
        case let .open(job):
            "open \(job.principal)"

        case let .loadPage(principal):
            "loadPage \(principal)"

        case let .tell(notification, run):
            "tell \(notification.rawValue) \(run.principal) \(run.number) \(run.state.rawValue)"

        case let .keep(run):
            "keep \(run.principal) \(run.number) \(run.problem ?? "")"

        case let .stop(principal, number):
            "stop \(principal) \(number)"

        case let .kill(principal):
            "kill \(principal)"

        case let .close(principal):
            "close \(principal)"

        case let .connect(connection):
            "connect \(connection.line)"

        case let .disconnect(connection):
            "disconnect \(connection.line)"

        case let .deliver(delivery):
            "deliver \(delivery.name) to \(delivery.listeners.joined(separator: ", "))"

        case let .wait(name, client, service):
            "wait \(client.line) for \(service) by \(name)"

        case let .refuse(name, client, refusal):
            "refuse \(client.line) by \(name): \(refusal.message)"
        }
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}

extension Connection {
    // MARK: - Property
    // `<id> <name> <client> -> <service>`.
    var line: String {
        "\(id) \(name) \(client.line) -> \(service.line)"
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}

extension Endpoint {
    // MARK: - Property
    // `<principal>#<run>@<lifecycle>`.
    var line: String {
        "\(principal)#\(run)@\(lifecycle)"
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
