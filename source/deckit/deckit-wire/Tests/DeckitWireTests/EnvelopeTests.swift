//
//  EnvelopeTests.swift
//  DeckitWireTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deck
import DeckitWire

// An envelope as the line that carries it, and back.
@Suite("Envelope")
struct EnvelopeTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("each envelope is written as its line", arguments: [
        (Envelope.tell(channel: "c", body: .string("hi")), #"{"body":"hi","channel":"c"}"#),
        (Envelope.ask(id: 3, channel: "c", body: .null), #"{"body":null,"channel":"c","id":3}"#),
        (Envelope.answer(id: 3, value: .number(1)), #"{"id":3,"value":1}"#),
        (Envelope.failure(id: 3, error: .string("no")), #"{"error":"no","id":3}"#)
    ])
    func writtenAsItsLine(envelope: Envelope, text: String) throws {
        // Given
        // When
        let line = try envelope.line()

        // Then
        #expect(line == Data((text + "\n").utf8))
        #expect(try Envelope(line: line.dropLast()) == envelope)
    }

    @Test("a body with line ends in it is still one line")
    func bodyWithLineEndsIsOneLine() throws {
        // Given
        let envelope = Envelope.tell(channel: "c", body: .object(["text": .string("a\nb\r\n")]))

        // When
        let line = try envelope.line()

        // Then
        #expect(line.filter { $0 == 0x0A }.count == 1)
        #expect(try Envelope(line: line.dropLast()) == envelope)
    }

    @Test("a body or value left out is null")
    func leftOutIsNull() throws {
        // Given
        // When
        let told = try Envelope(line: Data(#"{"channel":"c"}"#.utf8))
        let answered = try Envelope(line: Data(#"{"id":0}"#.utf8))

        // Then
        #expect(told == .tell(channel: "c", body: .null))
        #expect(answered == .answer(id: 0, value: .null))
    }

    @Test("what is not an envelope is refused", arguments: [
        "",
        "[]",
        "{",
        #"{"body":1}"#,
        #"{"channel":1,"body":1}"#,
        #"{"channel":"c","id":1.5}"#,
        #"{"channel":"c","id":-1}"#,
        #"{"id":"1","value":1}"#
    ])
    func notEnvelopeRefused(text: String) {
        // Given
        // When
        // Then
        #expect(throws: WireError.notEnvelope) { try Envelope(line: Data(text.utf8)) }
    }
}
