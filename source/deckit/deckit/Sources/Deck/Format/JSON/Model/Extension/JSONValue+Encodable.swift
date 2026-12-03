//
//  JSONValue+Encodable.swift
//  Deck
//
//  Created by JSilver on 12/3/26.
//

import Foundation

extension JSONValue {
    // MARK: - Property
    // MARK: - Initializer
    // The value `value` encodes as, each member of an object under its own name, read from no text: a node that holds
    // nothing is an empty object.
    public init(encoding value: any Encodable) throws {
        let node = JSONNode()
        try value.encode(to: JSONNodeEncoder(node: node, codingPath: []))
        self.init(node: node)
    }

    // MARK: - Public
    // MARK: - Private
    private init(node: JSONNode) {
        switch node.content {
        case .null:
            self = .null

        case let .bool(value):
            self = .bool(value)

        case let .number(value):
            self = .number(value.doubleValue)

        case let .string(value):
            self = .string(value)

        case let .array(nodes):
            self = .array(nodes.map(JSONValue.init(node:)))

        case let .object(nodes):
            self = .object(nodes.mapValues(JSONValue.init(node:)))

        case .empty:
            self = .object([:])
        }
    }
}
