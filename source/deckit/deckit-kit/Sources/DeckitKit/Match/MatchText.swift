//
//  MatchText.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// A text prepared for matching: its letters in lower case, and where its words start, worked out only when asked,
// since most texts fail before.
final class MatchText {
    // MARK: - Property
    let lower: [Unicode.Scalar]
    private let source: [Unicode.Scalar]
    private(set) lazy var starts: [Bool] = Self.wordStarts(source)

    // MARK: - Initializer
    init(_ text: String) {
        source = Array(text.unicodeScalars)
        lower = Array(text.lowercased().unicodeScalars)
    }

    // MARK: - Private
    // Where a word starts: the text's start, after a separator, a lower to upper step, Hangul meeting Latin.
    private static func wordStarts(_ text: [Unicode.Scalar]) -> [Bool] {
        text.indices.map { index in
            let kind = MatchLetter(text[index])
            guard index > 0 else { return kind != .other }
            let before = MatchLetter(text[index - 1])
            guard kind != .other else { return false }

            return before == .other
                || (before == .lower && kind == .upper)
                || ((before == .han) != (kind == .han) && before != .digit && kind != .digit)
        }
    }
}
