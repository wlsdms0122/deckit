//
//  FrameNote.swift
//  DeckitWire
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// A 64-byte note of the `frames` carrier, from a native process to the app: a new buffer of a surface, its IOSurface
// along as a Mach port, or a frame ready in one. As words: kind, surface id, generation, buffer index, width and height
// in pixels, scale times 1000, and a zero.
public struct FrameNote: Equatable, Sendable {
    // MARK: - Property
    // The name the app gives this carrier in its answer to `load`.
    public static let carrier = "frames"

    public let kind: FrameNoteKind
    public let surface: Int
    public let generation: UInt64
    public let index: Int
    public let width: Int
    public let height: Int
    public let scale: Double

    public var words: [UInt64] {
        [
            kind.rawValue,
            UInt64(surface),
            generation,
            UInt64(index),
            UInt64(width),
            UInt64(height),
            UInt64((scale * 1000).rounded()),
            0
        ]
    }

    // MARK: - Initializer
    public init(
        kind: FrameNoteKind,
        surface: Int,
        generation: UInt64,
        index: Int,
        width: Int,
        height: Int,
        scale: Double
    ) {
        self.kind = kind
        self.surface = surface
        self.generation = generation
        self.index = index
        self.width = width
        self.height = height
        self.scale = scale
    }

    // Nil for words of another count or kind, or numbers out of range.
    public init?(words: [UInt64]) {
        let limit = UInt64(Int32.max)
        guard words.count == 8, let kind = FrameNoteKind(rawValue: words[0]),
            [words[1], words[3], words[4], words[5], words[6]].allSatisfy({ $0 <= limit })
        else { return nil }
        self.init(
            kind: kind,
            surface: Int(words[1]),
            generation: words[2],
            index: Int(words[3]),
            width: Int(words[4]),
            height: Int(words[5]),
            scale: Double(words[6]) / 1000
        )
    }
}
