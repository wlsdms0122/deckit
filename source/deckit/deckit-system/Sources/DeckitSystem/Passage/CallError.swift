//
//  CallError.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// What a call is refused with as it crosses to the other side: an error's message, its kind and the stage it is
// refused at, each put back on the far side.
public struct CallError: Error, Equatable, CustomStringConvertible {
    // MARK: - Property
    public let message: String
    public let kind: String?
    public let stage: String?

    public var description: String { message }

    // MARK: - Initializer
    public init(_ message: String, kind: String? = nil, stage: String? = nil) {
        self.message = message
        self.kind = kind
        self.stage = stage
    }

    // A refusal of a call, as a channel's fields or the way it is asked refuse it.
    public static func refused(_ message: String) -> CallError {
        CallError(message, kind: "REFUSED", stage: "call")
    }

    // What `error` crosses as: a call's error as it is, a refusal of the core by its kind and stage, any other by its
    // text alone.
    public init(_ error: any Error) {
        switch error {
        case let error as CallError:
            self = error

        case let error as any Refusal:
            self.init(error.message, kind: error.kind, stage: error.stage)

        default:
            self.init("\(error)")
        }
    }

    // What a page sent as an error, `{ message, kind }`.
    init(_ value: JSONValue?) {
        guard case let .object(members)? = value else {
            self.init("\(value ?? .null)")
            return
        }
        self.init(
            members["message"]?.text ?? "",
            kind: members["kind"]?.text,
            stage: members["stage"]?.text
        )
    }

    // MARK: - Public
    public var value: JSONValue {
        .object([
            "message": .string(message),
            "kind": kind.map(JSONValue.string) ?? .null,
            "stage": stage.map(JSONValue.string) ?? .null
        ])
    }

    // MARK: - Private
}
