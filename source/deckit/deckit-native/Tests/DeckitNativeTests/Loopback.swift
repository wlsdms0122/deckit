//
//  Loopback.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Network
import Testing
import Deck
import Deckit
import DeckitSystem
import DeckitWire
@testable import DeckitWeb
@testable import DeckitNative

// A server of the test's own on the machine's loopback, a connection a request: `/set` sets the cookie `a=1`, and any
// other path answers the cookies and `x-asked` header it was sent.
final class Loopback: @unchecked Sendable {
    // MARK: - Property
    let address: String
    private let listener: NWListener

    // MARK: - Initializer
    private init(listener: NWListener, port: UInt16) {
        self.listener = listener
        self.address = "http://127.0.0.1:\(port)"
    }

    // MARK: - Public
    static func start() async throws -> Loopback {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            answer(connection, Data())
        }
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    continuation.resume(returning: listener.port?.rawValue ?? 0)

                case let .failed(error):
                    listener.stateUpdateHandler = nil
                    continuation.resume(throwing: error)

                default:
                    break
                }
            }
            listener.start(queue: .global())
        }

        return Loopback(listener: listener, port: port)
    }

    func stop() {
        listener.cancel()
    }

    // MARK: - Private
    private static func answer(_ connection: NWConnection, _ read: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, done, _ in
            let read = read + (data ?? Data())
            let text = String(decoding: read, as: UTF8.self)
            guard text.contains("\r\n\r\n") || done else { return answer(connection, read) }
            let lines = text.components(separatedBy: "\r\n")
            let path = lines.first?.split(separator: " ").dropFirst().first.map(String.init) ?? "/"
            let header = { (name: String) in
                lines.first { line in line.lowercased().hasPrefix(name + ":") }
                    .map { line in line.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces) } ?? ""
            }
            let (head, body) = if path == "/set" {
                ("200 OK\r\nSet-Cookie: a=1; Path=/; Max-Age=600", Data("set".utf8))
            } else {
                ("200 OK", Data("cookie: \(header("cookie")); asked: \(header("x-asked"))".utf8))
            }
            let answer = Data("HTTP/1.1 \(head)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8)
            connection.send(content: answer + body, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}
