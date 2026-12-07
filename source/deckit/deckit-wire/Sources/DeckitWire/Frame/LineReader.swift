//
//  LineReader.swift
//  DeckitWire
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// The lines of a stream taken in pieces as they come: each whole line, without its end, once its end has come; an
// empty line is none. A line longer than `limit` bytes throws `WireError.lineTooLong`, as soon as what has come of it
// is longer.
public struct LineReader: Sendable {
    // MARK: - Property
    public let limit: Int

    // What came after the last end, and how much of it was looked through for an end.
    private var rest: [UInt8] = []
    private var seen = 0

    // MARK: - Initializer
    public init(limit: Int) {
        self.limit = limit
    }

    // MARK: - Public
    // The lines `bytes` ends.
    public mutating func take(_ bytes: some Sequence<UInt8>) throws -> [Data] {
        rest.append(contentsOf: bytes)
        var lines: [Data] = []
        var start = 0
        while let end = rest[(start + seen)...].firstIndex(of: 0x0A) {
            guard end - start <= limit else { throw WireError.lineTooLong }
            if end > start { lines.append(Data(rest[start..<end])) }
            start = end + 1
            seen = 0
        }
        rest.removeFirst(start)
        seen = rest.count
        guard rest.count <= limit else { throw WireError.lineTooLong }
        return lines
    }

    // MARK: - Private
}
