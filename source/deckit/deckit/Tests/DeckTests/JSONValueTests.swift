//
//  JSONValueTests.swift
//  DeckTests
//
//  Created by JSilver on 11/7/26.
//

import Foundation
import Testing
@testable import Deck

@Suite("JSONValue")
struct JSONValueTests {
    // MARK: - Property
    private static let malformed = [
        "",
        "{",
        "{\"a\" 1}",
        "01",
        "1.",
        "-",
        "1e",
        "1e400",
        "tru",
        "\"a",
        "\"\u{1}\"",
        #""\x""#,
        #""\ud800""#,
        #""\udc00""#,
        #""\u+fff""#,
        "1 2",
        "'a'",
        "[1,]",
        "{\"a\":1,}",
        "\u{FEFF}1",
        "\u{A0}1",
        "\"\u{FEFF}",
        #""\ud83d\u0041""#,
        "-1e400",
        "+1",
        ".5",
        String(repeating: "[", count: 514) + String(repeating: "]", count: 514),
        String(repeating: "{\"a\":", count: 513) + "1" + String(repeating: "}", count: 513)
    ]

    // MARK: - Initializer
    // MARK: - Test
    @Test("each kind of value is read, with white space around it, escapes in strings, and booleans apart from numbers")
    func valuesAreRead() throws {
        // Given
        let text = #" { "a" : [null, true, false, 0, 1, -1.5e2, 12], "b": "q\"\\\/\b\f\n\r\té😀", "c": {} } "#

        // When
        let sut = try JSONValue(data: Data(text.utf8))

        // Then
        #expect(
            sut == .object([
                "a": .array([.null, .bool(true), .bool(false), .number(0), .number(1), .number(-150), .number(12)]),
                "b": .string("q\"\\/\u{8}\u{C}\n\r\t\u{E9}\u{1F600}"),
                "c": .object([:])
            ])
        )
    }

    @Test("a value that is not an array or an object is read on its own")
    func fragmentIsRead() throws {
        // Given
        let text = "true"

        // When
        let sut = try JSONValue(data: Data(text.utf8))

        // Then
        #expect(sut == .bool(true))
    }

    @Test("two names of one canonical form are two members, each with its value")
    func namesAreKeptBySequence() throws {
        // Given
        let text = "{\"caf\u{E9}\":1,\"cafe\u{301}\":2,\"view\":{\"\u{212B}\":3,\"\u{C5}\":4}}"

        // When
        let sut = try JSONValue(data: Data(text.utf8))

        // Then
        #expect(
            sut == .object([
                "caf\u{E9}": .number(1),
                "cafe\u{301}": .number(2),
                "view": .object(["\u{212B}": .number(3), "\u{C5}": .number(4)])
            ])
        )
    }

    @Test("a string that begins with U+FEFF keeps it, written as itself or escaped, as a value and as a name")
    func byteOrderMarkIsKept() throws {
        // Given
        let text = "{\"\u{FEFF}a\":[\"\u{FEFF}\",\"\\ufeffb\",\"\\uFEFF\u{FEFF}\"]}"

        // When
        let sut = try JSONValue(data: Data(text.utf8))

        // Then
        let items: [JSONValue] = [.string("\u{FEFF}"), .string("\u{FEFF}b"), .string("\u{FEFF}\u{FEFF}")]
        #expect(sut == .object(["\u{FEFF}a": .array(items)]))
    }

    @Test("an escape of a surrogate pair is one scalar")
    func surrogatePairIsOneScalar() throws {
        // Given
        let text = #"["\ud83d\ude00", "\uD834\uDD1E\u00e9\u0000"]"#

        // When
        let sut = try JSONValue(data: Data(text.utf8))

        // Then
        #expect(sut == .array([.string("\u{1F600}"), .string("\u{1D11E}\u{E9}\u{0}")]))
    }

    @Test("a number is read as the Double nearest it")
    func numbersAreRead() throws {
        // Given
        let text = "[0.10000000000000001, -0, 1e+21, 1E2, 9.9999999999999995e-08, 9223372036854775807, 1e-400, 12.5]"

        // When
        let sut = try JSONValue(data: Data(text.utf8))

        // Then
        let numbers: [Double] = [0.1, 0, 1e21, 100, 1e-7, 9_223_372_036_854_775_808, 0, 12.5]
        #expect(sut == .array(numbers.map(JSONValue.number)))
    }

    @Test("a value with 512 arrays and objects around it is read, and the first member of one name is kept")
    func deepValueIsRead() throws {
        // Given
        let text = String(repeating: "[", count: 511) + "{\"a\":1,\"a\":2}" + String(repeating: "]", count: 511)

        // When
        let sut = try JSONValue(data: Data(text.utf8))

        // Then
        let expected = (0..<511).reduce(JSONValue.object(["a": .number(1)])) { value, _ in .array([value]) }
        #expect(sut == expected)
    }

    @Test("a text that is not one JSON value is refused as corrupted data", arguments: malformed)
    func malformedIsRefused(text: String) {
        // Given
        // When
        let sut = Result { try JSONValue(data: Data(text.utf8)) }

        // Then
        #expect {
            try sut.get()
        } throws: { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return false }
            return context.codingPath.isEmpty
        }
    }
}
