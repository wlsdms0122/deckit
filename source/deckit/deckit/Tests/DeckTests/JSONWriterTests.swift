//
//  JSONWriterTests.swift
//  DeckTests
//
//  Created by JSilver on 11/7/26.
//

import Foundation
import Testing
@testable import Deck

@Suite("JSONWriter")
struct JSONWriterTests {
    // MARK: - Property
    private struct Sample: Encodable {
        let id = 3
        let large = Int64.max
        let reason: String? = nil
        let path = "a/b \"q\" \\ \n\t\r\u{8}\u{C}\u{1}\u{1F}\u{7F}\u{2028}\u{E9}\u{1F600}"
        let numbers = [0.1, 12, -0.0, 1e21, 1e20, 123_456_789_012.5, 1e-7, 3e15, 2.5]
        let empty: [String: [Int]] = ["a10": [], "a9": [], "B": []]
        let nested = [[Int]()]
    }

    private let sut = JSONWriter()

    // MARK: - Initializer
    // MARK: - Test
    @Test("a value whose names are apart is written as the JSON value JSONEncoder writes, compact or pretty")
    func valueIsWrittenAsFoundationWritesIt() throws {
        // Given
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let pretty = JSONWriter(options: [.prettyPrinted, .withoutEscapingSlashes])

        // When
        let written = try sut.write(Sample())
        let writtenPretty = try pretty.write(Sample())

        // Then
        let expected = try JSONValue(data: encoder.encode(Sample()))
        #expect(try JSONValue(data: written) == expected)
        #expect(try JSONValue(data: writtenPretty) == expected)
        #expect(!written.contains(UInt8(ascii: "\n")))
        let layout = "{\n  \"empty\" : {\n    \"a9\" : [\n\n    ],"
        #expect(String(decoding: writtenPretty, as: UTF8.self).hasPrefix(layout))
    }

    @Test("two names of one canonical form are two members, in a fixed order")
    func namesAreKeptBySequence() throws {
        // Given
        let value = JSONValue.object(["view": .object(["caf\u{E9}": .number(1), "cafe\u{301}": .number(2)])])

        // When
        let written = try sut.write(value)

        // Then
        #expect(String(decoding: written, as: UTF8.self) == "{\"view\":{\"cafe\u{301}\":2,\"caf\u{E9}\":1}}")
        #expect(try JSONValue(data: written) == value)
    }

    @Test("a value is written byte for byte as JSONSerialization writes it, compact, pretty or with slashes as is")
    func valueIsWrittenAsSerializationWritesIt() throws {
        // Given
        var generator = SystemRandomNumberGenerator()
        let values = (0..<200).map { _ in Self.value(depth: 0, using: &generator) }
        let layouts: [(JSONWriter.Options, JSONSerialization.WritingOptions)] = [
            ([], []),
            ([.prettyPrinted], [.prettyPrinted]),
            ([.prettyPrinted, .withoutEscapingSlashes], [.prettyPrinted, .withoutEscapingSlashes])
        ]

        for (options, writingOptions) in layouts {
            for value in values {
                // When
                let written = try JSONWriter(options: options).write(value)

                // Then
                let expected = try JSONSerialization.data(
                    withJSONObject: Self.object(of: value),
                    options: writingOptions.union([.sortedKeys, .fragmentsAllowed])
                )
                #expect(String(decoding: written, as: UTF8.self) == String(decoding: expected, as: UTF8.self))
            }
        }
    }

    @Test("an integer is written as itself, and a floating point number with 17 significant digits")
    func numbersAreWritten() throws {
        // Given
        struct Numbers: Encodable {
            let numbers: [Double] = [0.1, 12, 1e21, 1e16, 1e17, 1e-7, 2.5]
            let float: Float = 0.1
            let large = Int64.max
            let small = Int64.min
            let unsigned = UInt64.max
        }

        // When
        let written = try sut.write(Numbers())

        // Then
        #expect(
            String(decoding: written, as: UTF8.self) == """
                {"float":0.10000000149011612,"large":9223372036854775807,"numbers":[0.10000000000000001,12,1e+21,\
                10000000000000000,1e+17,9.9999999999999995e-08,2.5],"small":-9223372036854775808,\
                "unsigned":18446744073709551615}
                """
        )
    }

    @Test("a negative zero is written as 0")
    func negativeZeroIsZero() throws {
        // Given
        let value = JSONValue.array([.number(-0.0), .number(0)])

        // When
        let written = try sut.write(value)

        // Then
        #expect(String(decoding: written, as: UTF8.self) == "[0,0]")
    }

    @Test("a string that begins with U+FEFF keeps it, as a value and as a name")
    func byteOrderMarkIsKept() throws {
        // Given
        let value = JSONValue.object(["\u{FEFF}a": .array([.string("\u{FEFF}"), .string("\u{FEFF}\u{FEFF}b")])])

        // When
        let written = try sut.write(value)

        // Then
        #expect(String(decoding: written, as: UTF8.self) == "{\"\u{FEFF}a\":[\"\u{FEFF}\",\"\u{FEFF}\u{FEFF}b\"]}")
        #expect(try JSONValue(data: written) == value)
    }

    @Test("a number JSON does not write is refused")
    func nonFiniteIsRefused() {
        // Given
        // When
        let written = Result { try sut.write(JSONValue.number(.infinity)) }

        // Then
        #expect(throws: EncodingError.self) { try written.get() }
    }

    // MARK: - Private
    private static let names: [JSONName] = [
        "a9", "a10", "a010", "A", "a", "B", "b", "\u{DF}", "ss", "\u{FF42}", "", " ", "-", "_", "~", "0", "00", "1.5",
        "\u{3042}", "\u{30A2}", "caf\u{E9}", "cafe\u{301}", "\u{1F600}", "x2y10", "x02y9", "\u{C9}", "e", "\u{FB01}",
        "\u{130}", "\u{131}", "a\u{0}", "\u{2028}", "\u{661}", "\u{FF11}", "1", "a/b"
    ]
    private static let strings = [
        "", "a/b \"q\" \\ \n\t\r\u{8}\u{C}\u{0}\u{B}\u{1F}\u{7F}", "\u{2028}\u{E9}\u{1F600}", "a\u{FEFF}", "cafe\u{301}"
    ]

    private static func value(depth: Int, using generator: inout SystemRandomNumberGenerator) -> JSONValue {
        switch Int.random(in: depth < 3 ? 0...7 : 0...4, using: &generator) {
        case 0:
            return .null

        case 1:
            return .bool(Bool.random(using: &generator))

        case 2:
            let integer = Double(Int.random(in: -1_000_000...1_000_000, using: &generator))
            let scale = [1, 0.1, 1e-9, 1e15, 1e17, 1e300, 3][Int.random(in: 0...6, using: &generator)]
            return .number(integer * scale)

        case 3:
            return .number(Double(bitPattern: UInt64.random(in: 0...0x7FEF_FFFF_FFFF_FFFF, using: &generator)))

        case 4:
            return .string(strings.randomElement(using: &generator)!)

        case 5:
            let count = Int.random(in: 0...4, using: &generator)
            return .array((0..<count).map { _ in value(depth: depth + 1, using: &generator) })

        default:
            let count = Int.random(in: 0...names.count, using: &generator)
            let members = names.shuffled(using: &generator).prefix(count).map { name in
                (name, value(depth: depth + 1, using: &generator))
            }
            return .object(Dictionary(uniqueKeysWithValues: members))
        }
    }

    // `value` as JSONSerialization takes it: an object is an NSMutableDictionary, which holds names apart by their
    // UTF-16 code units.
    private static func object(of value: JSONValue) -> Any {
        switch value {
        case .null:
            NSNull()

        case let .bool(value):
            NSNumber(value: value)

        case let .number(value):
            NSNumber(value: value)

        case let .string(value):
            value

        case let .array(values):
            values.map(object(of:))

        case let .object(members):
            members.reduce(into: NSMutableDictionary()) { dictionary, member in
                dictionary[member.key.text] = object(of: member.value)
            }
        }
    }
}
