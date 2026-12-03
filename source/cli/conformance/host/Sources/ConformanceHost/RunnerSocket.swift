//
//  RunnerSocket.swift
//  ConformanceHost
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Network
import Deck

// The socket to the runner on the loopback address, a JSON message a line each way: `heard(message)` for each line
// the runner sends, and `closed()` once it closed.
@MainActor
final class RunnerSocket {
    // MARK: - Property
    private let connection: NWConnection
    private let heard: @MainActor (JSONValue) -> Void
    private let closed: @MainActor () -> Void
    private var buffered = Data()

    // MARK: - Initializer
    init(
        port: UInt16,
        heard: @escaping @MainActor (JSONValue) -> Void,
        closed: @escaping @MainActor () -> Void
    ) {
        connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port) ?? .any, using: .tcp)
        self.heard = heard
        self.closed = closed
    }

    // MARK: - Public
    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .failed, .cancelled:
                    self?.closed()

                default:
                    break
                }
            }
        }
        connection.start(queue: .main)
        receive()
    }

    func say(_ message: JSONValue) {
        guard var line = try? JSONEncoder().encode(message) else { return }
        line.append(0x0A)
        connection.send(content: line, completion: .contentProcessed { _ in })
    }

    // MARK: - Private
    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, complete, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let data { self.take(data) }
                if complete || error != nil {
                    self.closed()
                } else {
                    self.receive()
                }
            }
        }
    }

    private func take(_ data: Data) {
        buffered.append(data)
        while let end = buffered.firstIndex(of: 0x0A) {
            let line = buffered[buffered.startIndex..<end]
            buffered = Data(buffered[buffered.index(after: end)...])
            guard let message = try? JSONDecoder().decode(JSONValue.self, from: line) else { continue }
            heard(message)
        }
    }
}
