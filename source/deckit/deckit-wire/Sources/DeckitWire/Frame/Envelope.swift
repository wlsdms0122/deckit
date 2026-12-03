//
//  Envelope.swift
//  DeckitWire
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// What crosses a connection, a line of JSON each: a body told on a channel `{ channel, body }`, one asked on a channel
// `{ channel, body, id }`, and the answer to a question under its id, its value `{ id, value }` or its error
// `{ id, error }`. A body or value left out is null.
public enum Envelope: Equatable, Sendable {
    case tell(channel: String, body: JSONValue)
    case ask(id: Int, channel: String, body: JSONValue)
    case answer(id: Int, value: JSONValue)
    case failure(id: Int, error: JSONValue)

    // MARK: - Property
    public var json: JSONValue {
        switch self {
        case let .tell(channel, body):
            .object(["channel": .string(channel), "body": body])

        case let .ask(id, channel, body):
            .object(["channel": .string(channel), "body": body, "id": .number(Double(id))])

        case let .answer(id, value):
            .object(["id": .number(Double(id)), "value": value])

        case let .failure(id, error):
            .object(["id": .number(Double(id)), "error": error])
        }
    }

    // MARK: - Initializer
    // The envelope `json` is; anything else throws `WireError.notEnvelope`.
    public init(json: JSONValue) throws {
        guard case let .object(members) = json else { throw WireError.notEnvelope }
        let id = try members["id"].map(Self.id)
        switch (members["channel"], id) {
        case let (.string(channel)?, nil):
            self = .tell(channel: channel, body: members["body"] ?? .null)

        case let (.string(channel)?, id?):
            self = .ask(id: id, channel: channel, body: members["body"] ?? .null)

        case let (nil, id?) where members["error"] == nil:
            self = .answer(id: id, value: members["value"] ?? .null)

        case let (nil, id?):
            self = .failure(id: id, error: members["error"] ?? .null)

        default:
            throw WireError.notEnvelope
        }
    }

    // The envelope a line holds, without its end.
    public init(line: Data) throws {
        guard let json = try? JSONValue(data: line) else { throw WireError.notEnvelope }
        try self.init(json: json)
    }

    // MARK: - Public
    // The envelope as its line, the end included.
    public func line() throws -> Data {
        var line = try JSONWriter().write(json)
        line.append(0x0A)
        return line
    }

    // MARK: - Private
    private static func id(_ value: JSONValue) throws -> Int {
        guard case let .number(number) = value, number >= 0, number < 0x1p53, number.rounded() == number else {
            throw WireError.notEnvelope
        }
        return Int(number)
    }
}
