//
//  Outside.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// The transport connections that arrive from outside. Nobody made one, so whose it is, is a claim: main relays the
// claimant's proof to the core, which alone checks it against the keys authorized for the principal, and learns the
// principal only from what the core answers. The principal is a user, who sits at a seat once the core admits it, at
// once or after it asked to sit. From then on the transport connection hosts a run of that user's job as a page hosts
// one, and what it sends is that run's, held to the guards a page's is held to.
@MainActor
public final class Outside {
    // MARK: - Property
    private let core: Core
    private let passage: Passage
    private let runner: Runner
    private let seats: Seats
    private let transport: any MachineTransport
    private let path: String
    private let log: Log
    private var sequence = 0

    // MARK: - Initializer
    // `path` is where it listens.
    public init(
        core: Core,
        passage: Passage,
        runner: Runner,
        seats: Seats,
        transport: any MachineTransport,
        path: String,
        log: Log
    ) {
        self.core = core
        self.passage = passage
        self.runner = runner
        self.seats = seats
        self.transport = transport
        self.path = path
        self.log = log
    }

    // MARK: - Public
    public func start() {
        do {
            _ = try transport.listen(at: path, limit: OutsideWire.limitBefore) { [unowned self] connection in
                open(connection)
            }
        } catch {
            log.error("nothing listens at \(path): \(error)")
        }
    }

    // MARK: - Private
    private func open(_ connection: any TransportConnection) -> TransportListener {
        sequence += 1
        let page = OutsideConnection(
            name: "t\(sequence)",
            connection: connection,
            core: core,
            runner: runner,
            seats: seats
        )
        page.listener = passage

        return TransportListener(line: page.receive, end: page.end)
    }
}
