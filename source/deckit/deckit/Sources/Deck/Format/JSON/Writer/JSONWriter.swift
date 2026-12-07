//
//  JSONWriter.swift
//  Deck
//
//  Created by JSilver on 11/7/26.
//

import Foundation

// A value as JSON text in UTF-8, each string by its Unicode scalars, each member of an object under its own name, two
// names of one canonical form as two. The members of an object are in the order of their names compared numerically
// and without case, ties broken by their characters. `options` lay the text out: compact with none.
public struct JSONWriter {
    public struct Options: OptionSet, Sendable {
        // MARK: - Property
        // Each member and item on a line of its own, indented by two spaces a level, a name and its value apart by
        // " : ", and an empty array or object with an empty line inside.
        public static let prettyPrinted = Options(rawValue: 1 << 0)
        // "/" written as itself, not escaped.
        public static let withoutEscapingSlashes = Options(rawValue: 1 << 1)

        public let rawValue: Int

        // MARK: - Initializer
        public init(rawValue: Int) {
            self.rawValue = rawValue
        }
    }

    // MARK: - Property
    private static let locale = Locale(identifier: "")

    private let options: Options

    // MARK: - Initializer
    public init(options: Options = []) {
        self.options = options
    }

    // MARK: - Public
    public func write(_ value: any Encodable) throws -> Data {
        let node = JSONNode()
        try value.encode(to: JSONNodeEncoder(node: node, codingPath: []))
        var text = ""
        write(node, level: 0, into: &text)
        return Data(text.utf8)
    }

    // MARK: - Private
    // A node that holds nothing is an empty object.
    private func write(_ node: JSONNode, level: Int, into text: inout String) {
        switch node.content {
        case .null:
            text += "null"

        case let .bool(value):
            text += value ? "true" : "false"

        case let .number(value):
            text += Self.text(of: value)

        case let .string(value):
            write(value, into: &text)

        case let .array(nodes):
            write(nodes.map { node in (nil, node) }, open: "[", close: "]", level: level, into: &text)

        case let .object(nodes):
            let members = nodes
                .sorted { member, other in Self.precedes(member.key.text, other.key.text) }
                .map { name, node in (name.text as String?, node) }
            write(members, open: "{", close: "}", level: level, into: &text)

        case .empty:
            write([], open: "{", close: "}", level: level, into: &text)
        }
    }

    // The members of an array or an object: an item has no name.
    private func write(
        _ members: [(String?, JSONNode)],
        open: String,
        close: String,
        level: Int,
        into text: inout String
    ) {
        let pretty = options.contains(.prettyPrinted)
        text += pretty ? open + "\n" : open
        for (offset, (name, node)) in members.enumerated() {
            if offset > 0 {
                text += pretty ? ",\n" : ","
            }
            if pretty {
                text += String(repeating: " ", count: (level + 1) * 2)
            }
            if let name {
                write(name, into: &text)
                text += pretty ? " : " : ":"
            }
            write(node, level: level + 1, into: &text)
        }
        if pretty {
            text += "\n" + String(repeating: " ", count: level * 2)
        }
        text += close
    }

    private func write(_ string: String, into text: inout String) {
        text += "\""
        for scalar in string.unicodeScalars {
            switch scalar {
            case "\"":
                text += "\\\""

            case "\\":
                text += "\\\\"

            case "/" where !options.contains(.withoutEscapingSlashes):
                text += "\\/"

            case "\u{8}":
                text += "\\b"

            case "\t":
                text += "\\t"

            case "\n":
                text += "\\n"

            case "\u{C}":
                text += "\\f"

            case "\r":
                text += "\\r"

            case "\u{0}"..."\u{1F}":
                text += "\\u00" + (scalar.value < 0x10 ? "0" : "") + String(scalar.value, radix: 16)

            default:
                text.unicodeScalars.append(scalar)
            }
        }
        text += "\""
    }

    // A floating point number with 17 significant digits, a negative zero as zero, an integer as itself.
    private static func text(of number: NSNumber) -> String {
        switch UInt8(bitPattern: number.objCType.pointee) {
        case UInt8(ascii: "d"), UInt8(ascii: "f"):
            String(format: "%.17g", number.doubleValue == 0 ? 0 : number.doubleValue)

        case UInt8(ascii: "Q"):
            String(number.uint64Value)

        default:
            String(number.int64Value)
        }
    }

    private static func precedes(_ name: String, _ other: String) -> Bool {
        let options: String.CompareOptions = [.numeric, .caseInsensitive, .forcedOrdering]
        return name.compare(other, options: options, range: nil, locale: locale) == .orderedAscending
    }
}
