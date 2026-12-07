//
//  FakeTransport.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitSystem

// The transport as a test stands it in: it listens nowhere, keeps where it was asked to listen, and a party arrives
// when the test says (`arrive`). `refuses` makes it say nothing listens.
@MainActor
final class FakeTransport: MachineTransport {
    // MARK: - Property
    var refuses = false
    private(set) var listened: [(path: String, limit: Int)] = []
    private(set) var stopped = 0
    private var opened: (@MainActor (any TransportConnection) -> TransportListener)?

    // MARK: - Initializer
    init() {}

    // MARK: - Lifecycle
    func listen(
        at path: String,
        limit: Int,
        opened: @escaping @MainActor (any TransportConnection) -> TransportListener
    ) throws -> () -> Void {
        if refuses { throw CallError("nothing listens at \(path)") }
        listened.append((path, limit))
        self.opened = opened
        return { [weak self] in self?.stopped += 1 }
    }

    // MARK: - Public
    // A party arrives on a transport connection of its own.
    func arrive() -> FakeConnection {
        let limit = listened.last?.limit ?? 0
        let connection = FakeConnection(limit: limit)
        if let opened { connection.listener = opened(connection) }
        return connection
    }

    // MARK: - Private
}

// A transport connection as a test stands it in: it keeps each line sent to the party, as JSON, and the limits it
// was set to; the test sends for the party (`receive`) and leaves (`leave`).
@MainActor
final class FakeConnection: TransportConnection {
    // MARK: - Property
    var listener: TransportListener?
    private(set) var sent: [JSONValue] = []
    private(set) var limits: [Int]
    private(set) var closed = false
    // `heard(message)` runs as each line is sent to the party.
    var heard: (JSONValue) -> Void = { _ in }

    // MARK: - Initializer
    init(limit: Int) {
        limits = [limit]
    }

    // MARK: - Lifecycle
    func send(_ line: String) {
        guard !closed else { return }
        let message = (try? JSONValue(data: Data(line.utf8))) ?? .string(line)
        sent.append(message)
        heard(message)
    }

    func limit(_ bytes: Int) {
        limits.append(bytes)
    }

    func close() {
        guard !closed else { return }
        closed = true
        listener?.end()
    }

    // MARK: - Public
    // The party sends `line`: one longer than the limit closes the connection.
    func receive(_ line: String) {
        guard !closed else { return }
        guard line.utf8.count <= limits.last ?? 0 else { return close() }
        listener?.line(line)
    }

    func leave() {
        close()
    }

    // MARK: - Private
}
