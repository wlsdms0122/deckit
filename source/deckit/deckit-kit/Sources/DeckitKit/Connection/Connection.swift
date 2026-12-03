//
//  Connection.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import os
import Deck
import DeckitWire

// The module's end of its connection to the app: envelopes a line each, written in order off the caller's thread, and
// the module's own questions waiting for their answers by id. A write that fails ends the stream.
final class Connection: Sendable {
    // MARK: - Property
    private let descriptor: Int32
    private let writing = DispatchQueue(label: "deckit.kit.writing")
    private let asks = OSAllocatedUnfairLock<(next: Int, waiting: [Int: CheckedContinuation<JSONValue, any Error>])>(
        initialState: (1, [:])
    )

    // MARK: - Initializer
    init(descriptor: Int32) {
        self.descriptor = descriptor
        var on: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    }

    // MARK: - Public
    func send(_ envelope: Envelope) {
        guard let line = try? envelope.line() else { return }
        writing.async { [self] in
            var rest = line[...]
            while !rest.isEmpty {
                let written = rest.withUnsafeBytes { write(descriptor, $0.baseAddress, $0.count) }
                if written < 0, errno == EINTR { continue }
                guard written > 0 else { return close() }
                rest = rest.dropFirst(written)
            }
        }
    }

    // What the app answers to `body` asked on `channel`; its failure throws its `ModuleError`.
    func ask(_ channel: String, _ body: JSONValue) async throws -> JSONValue {
        try await withCheckedThrowingContinuation { continuation in
            let id = asks.withLock { asks in
                defer { asks.next += 1 }
                asks.waiting[asks.next] = continuation
                return asks.next
            }
            send(.ask(id: id, channel: channel, body: body))
        }
    }

    // Each envelope read, handed to `heard` but the answers to the module's questions, until the end of the stream or a
    // line that is not an envelope.
    func read(limit: Int, heard: (Envelope) -> Void) {
        var reader = LineReader(limit: limit)
        var buffer = [UInt8](repeating: 0, count: 65536)
        while true {
            let count = Darwin.read(descriptor, &buffer, buffer.count)
            if count < 0, errno == EINTR { continue }
            guard count > 0 else { return }
            do {
                for line in try reader.take(buffer[..<count]) {
                    switch try Envelope(line: line) {
                    case let .answer(id, value):
                        waiting(id)?.resume(returning: value)

                    case let .failure(id, error):
                        waiting(id)?.resume(throwing: Self.error(error))

                    case let envelope:
                        heard(envelope)
                    }
                }
            } catch {
                return close()
            }
        }
    }

    // MARK: - Private
    private func close() {
        shutdown(descriptor, SHUT_RDWR)
    }

    private func waiting(_ id: Int) -> CheckedContinuation<JSONValue, any Error>? {
        asks.withLock { $0.waiting.removeValue(forKey: id) }
    }

    private static func error(_ json: JSONValue) -> ModuleError {
        guard case let .object(members) = json else { return ModuleError("\(Value(json))") }
        let kind: String? = if case let .string(kind)? = members["kind"] { kind } else { nil }
        let message: String = if case let .string(message)? = members["message"] { message } else { "\(Value(json))" }
        return ModuleError(kind: kind, message)
    }
}
