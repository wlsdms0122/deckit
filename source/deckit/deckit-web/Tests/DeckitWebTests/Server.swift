//
//  Server.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Network

// A server of the test's own on the machine's loopback, a connection a request: `/set` sets the cookie `a=1`,
// `/session` the cookie `s=1` with no expiry, `/echo` answers the cookies and `x-asked` header it was sent,
// `/redirect` sends to `/echo`, `/large` answers 5 MiB.
final class Server: @unchecked Sendable {
    // MARK: - Property
    let address: String
    private let listener: NWListener

    // MARK: - Initializer
    private init(listener: NWListener, port: UInt16) {
        self.listener = listener
        self.address = "http://127.0.0.1:\(port)"
    }

    // MARK: - Public
    // A page that takes the screen as it loads, its title what it was answered.
    static let screen = """
        <!doctype html><title></title><script>navigator.mediaDevices.getDisplayMedia({ video: true })
            .then(() => document.title = 'taken', (error) => document.title = error.name)</script>
        """

    static func start() async throws -> Server {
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

        return Server(listener: listener, port: port)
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
            let (head, body): (String, Data) = switch path {
            case "/set": ("200 OK\r\nSet-Cookie: a=1; Path=/; Max-Age=600", Data("set".utf8))
            case "/session": ("200 OK\r\nSet-Cookie: s=1; Path=/", Data("session".utf8))
            case "/redirect": ("302 Found\r\nLocation: /echo", Data())
            case "/large": ("200 OK", Data(count: 5 * 1024 * 1024))
            case "/screen": ("200 OK\r\nContent-Type: text/html", Data(Self.screen.utf8))
            default: ("200 OK", Data("cookie: \(header("cookie")); asked: \(header("x-asked"))".utf8))
            }
            let answer = Data("HTTP/1.1 \(head)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8)
            connection.send(content: answer + body, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}
