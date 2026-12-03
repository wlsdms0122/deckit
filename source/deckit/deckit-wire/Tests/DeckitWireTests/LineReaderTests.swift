//
//  LineReaderTests.swift
//  DeckitWireTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import DeckitWire

// The lines of a stream taken in pieces.
@Suite("LineReader")
struct LineReaderTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a line in pieces is taken once its end comes")
    func lineInPiecesTakenAtItsEnd() throws {
        // Given
        var sut = LineReader(limit: 16)

        // When
        let first = try sut.take(Array("ab".utf8))
        let second = try sut.take(Array("c".utf8))
        let third = try sut.take(Array("d\ne".utf8))

        // Then
        #expect(first.isEmpty)
        #expect(second.isEmpty)
        #expect(third == [Data("abcd".utf8)])
        #expect(try sut.take(Array("\n".utf8)) == [Data("e".utf8)])
    }

    @Test("every line a piece ends is taken, an empty one none")
    func everyLineOfPieceTaken() throws {
        // Given
        var sut = LineReader(limit: 16)

        // When
        let lines = try sut.take(Array("a\n\nb\nc\nd".utf8))

        // Then
        #expect(lines == [Data("a".utf8), Data("b".utf8), Data("c".utf8)])
    }

    @Test("a line as long as the limit is taken")
    func lineAtLimitTaken() throws {
        // Given
        var sut = LineReader(limit: 4)

        // When
        let lines = try sut.take(Array("abcd\nabcd\n".utf8))

        // Then
        #expect(lines == [Data("abcd".utf8), Data("abcd".utf8)])
    }

    @Test("a line longer than the limit is refused")
    func lineOverLimitRefused() {
        // Given
        var sut = LineReader(limit: 4)

        // When
        // Then
        #expect(throws: WireError.lineTooLong) { try sut.take(Array("abcde\n".utf8)) }
    }

    @Test("a line is refused as soon as what came of it is longer than the limit")
    func unendedLineOverLimitRefused() throws {
        // Given
        var sut = LineReader(limit: 4)

        // When
        let first = try sut.take(Array("a\nbcd".utf8))

        // Then
        #expect(first == [Data("a".utf8)])
        #expect(throws: WireError.lineTooLong) { try sut.take(Array("ef".utf8)) }
    }
}
