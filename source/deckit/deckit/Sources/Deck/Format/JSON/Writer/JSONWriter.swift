//
//  JSONWriter.swift
//  Deck
//
//  Created by JSilver on 11/7/26.
//

import Foundation

// A value as JSON text, each member of an object under its own name, two names of one canonical form as two, and the
// members of an object in a fixed order of their names. `options` lay the text out: compact with none.
public struct JSONWriter {
    // MARK: - Property
    private let options: JSONSerialization.WritingOptions

    // MARK: - Initializer
    public init(options: JSONSerialization.WritingOptions = []) {
        self.options = options.union([.sortedKeys, .fragmentsAllowed])
    }

    // MARK: - Public
    public func write(_ value: any Encodable) throws -> Data {
        let node = JSONNode()
        try value.encode(to: JSONNodeEncoder(node: node, codingPath: []))
        let mark = Data("<\(UUID().uuidString)>".utf8)
        var text = try JSONSerialization.data(withJSONObject: object(of: node, mark: mark), options: options)
        while let found = text.range(of: mark) {
            text.replaceSubrange(found, with: Data("\u{FEFF}".utf8))
        }
        return text
    }

    // MARK: - Private
    // The node as JSONSerialization writes it. An object is an NSMutableDictionary, which holds two names apart while
    // their UTF-16 code units differ, and a node that holds nothing is an empty object. JSONSerialization drops a
    // U+FEFF that begins a string value: that one is held as `mark`, put back in the text written.
    private func object(of node: JSONNode, mark: Data) -> Any {
        switch node.content {
        case .null:
            return NSNull()

        case let .bool(value):
            return NSNumber(value: value)

        case let .number(value):
            return value

        case let .string(value):
            guard value.unicodeScalars.first == "\u{FEFF}" else { return value }
            return String(decoding: mark, as: UTF8.self) + String(value.unicodeScalars.dropFirst())

        case let .array(nodes):
            return nodes.map { node in object(of: node, mark: mark) }

        case let .object(nodes):
            let members = NSMutableDictionary()
            for (name, node) in nodes {
                members[name.text] = object(of: node, mark: mark)
            }
            return members

        case .empty:
            return NSDictionary()
        }
    }
}
