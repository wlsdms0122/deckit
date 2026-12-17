//
//  Match.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// The SDK's matching (deckit-sdk/match), so a query finds the same entries in the same order on both hosts: each
// word typed is found as typed, at word starts or as the words' initials, or its letters in order, apart; a Hangul
// consonant finds a syllable it starts, and a last final consonant is also tried let go.
public enum Match {
    private static let matchScore = 16.0
    private static let wordStartBonus = 10.0
    private static let firstLetterBonus = 4.0
    private static let runBonus = 6.0
    private static let gapOpen = 3.0
    private static let gapExtend = 1.0

    // How `query` finds `text`, as an entry's name: nil where a word of it is not in it.
    public static func find(_ text: String, _ query: String) -> MatchFound? {
        find(in: [MatchField(text, isName: true)], query)
    }

    // How `query` finds an entry by its `fields`: each word in the field that finds it best, nil where one is in
    // none. A name typed out in full beats its words one by one.
    public static func find(in fields: [MatchField], _ query: String) -> MatchFound? {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map { Array($0.unicodeScalars) }
        guard !words.isEmpty, !fields.isEmpty else { return nil }
        let texts = fields.map { MatchText($0.text) }
        var tier = MatchTier.exact
        var raw = MatchTier.exact
        var score = 0.0
        var positions = Set<Int>()
        for word in words {
            var best: MatchFound?
            var bestIndex = -1
            for (index, field) in fields.enumerated() {
                guard let found = typed(texts[index], word) else { continue }
                let capped = MatchFound(
                    tier: min(found.tier, field.cap),
                    raw: found.tier,
                    score: found.score * field.weight,
                    at: found.positions
                )
                if best.map(capped.beats) ?? true {
                    best = capped
                    bestIndex = index
                }
            }
            guard let best else { return nil }
            tier = min(tier, best.tier)
            raw = min(raw, best.raw)
            score += best.score
            let inName = bestIndex == 0 ? best.at : typed(texts[0], word)?.positions
            positions.formUnion(inName ?? [])
        }
        if words.count > 1 {
            let phrase = Array(words.joined(separator: [" "]))
            for (index, field) in fields.enumerated() where field.isName {
                guard let found = typed(texts[index], phrase), found.tier > tier else { continue }
                tier = found.tier
                raw = found.tier
                score = found.score * field.weight * Double(words.count)
                if index == 0 { positions = Set(found.positions) }
            }
        }

        return MatchFound(tier: tier, raw: raw, score: score, at: positions.sorted())
    }

    private static func typed(_ text: MatchText, _ word: [Unicode.Scalar]) -> MatchPlacing? {
        let asTyped = placing(text, word)
        guard let letGo = Hangul.letGoFinal(word), let asLetGo = placing(text, letGo) else { return asTyped }

        return asLetGo.beats(asTyped) ? asLetGo : asTyped
    }

    // Both the plain occurrence and the table's best alignment are tried, the better tier winning: the table may
    // take an earlier "a" than the one meant, and "rt" is the initials of "Report Tool" though it also stands inside
    // "Report". Letters together score by how early and how short.
    private static func placing(_ text: MatchText, _ word: [Unicode.Scalar]) -> MatchPlacing? {
        guard !text.lower.isEmpty, !word.isEmpty, isInOrder(text.lower, word) else { return nil }
        let aligned = align(text, word)
        let placings = [placePlainly(text, word), aligned?.positions].compactMap { $0 }
        var best: MatchPlacing?
        for positions in placings {
            let score = isTogether(positions)
                ? 1000 - Double(positions[0]) - Double(text.lower.count) * 0.1
                : aligned?.score ?? 0
            let candidate = MatchPlacing(tier: tier(of: positions, in: text), score: score, positions: positions)
            if candidate.beats(best) { best = candidate }
        }

        return best
    }

    // A cheap filter before the table: most texts fail it.
    private static func isInOrder(_ lower: [Unicode.Scalar], _ word: [Unicode.Scalar]) -> Bool {
        var found = 0
        for letter in lower where isSame(letter, word[found]) {
            found += 1
            if found == word.count { return true }
        }

        return false
    }

    // The first occurrence of `word` at a word start, else its first occurrence.
    private static func placePlainly(_ text: MatchText, _ word: [Unicode.Scalar]) -> [Int]? {
        let lower = text.lower
        guard lower.count >= word.count else { return nil }
        var first: Int?
        for index in 0...(lower.count - word.count) where lower[index..<(index + word.count)].elementsEqual(word) {
            if first == nil { first = index }
            if text.starts[index] {
                first = index
                break
            }
        }

        return first.map { first in Array(first..<(first + word.count)) }
    }

    // A gap costs `gapOpen` plus `gapExtend` per letter after the first. The best column to jump from is kept as its
    // score plus its column times `gapExtend`, so one comparison finds it and the table stays word length by text
    // length.
    private static func align(_ text: MatchText, _ word: [Unicode.Scalar]) -> MatchAlignment? {
        let lower = text.lower
        let starts = text.starts
        let none = -Double.infinity
        var previous = [Double](repeating: none, count: lower.count)
        var trace: [[Int]] = []
        for row in word.indices {
            var current = [Double](repeating: none, count: lower.count)
            var cameFrom = [Int](repeating: -1, count: lower.count)
            var reach = none
            var reachFrom = -1
            for column in lower.indices {
                // The latest column a jump to this one can start from: one letter skipped.
                let jumpFrom = column - 2
                if row > 0, jumpFrom >= 0, previous[jumpFrom] > none,
                    previous[jumpFrom] + Double(jumpFrom) * gapExtend > reach {
                    reach = previous[jumpFrom] + Double(jumpFrom) * gapExtend
                    reachFrom = jumpFrom
                }
                guard isSame(lower[column], word[row]) else { continue }
                let gain = matchScore
                    + (starts[column] ? wordStartBonus : 0)
                    + (row == 0 && column == 0 ? firstLetterBonus : 0)
                if row == 0 {
                    current[column] = gain - Double(min(column, 8)) * 0.5
                    continue
                }
                let run = column >= 1 && previous[column - 1] > none ? previous[column - 1] + gain + runBonus : none
                let jump = reachFrom >= 0 ? reach - Double(column - 2) * gapExtend - gapOpen + gain : none
                if run >= jump, run > none {
                    current[column] = run
                    cameFrom[column] = column - 1
                } else if jump > none {
                    current[column] = jump
                    cameFrom[column] = reachFrom
                }
            }
            trace.append(cameFrom)
            previous = current
        }
        var end = -1
        var score = none
        for column in lower.indices where previous[column] > score {
            score = previous[column]
            end = column
        }
        guard end >= 0 else { return nil }
        var positions = [Int](repeating: 0, count: word.count)
        var column = end
        for row in word.indices.reversed() {
            positions[row] = column
            column = trace[row][column]
        }

        return MatchAlignment(score: score, positions: positions)
    }

    private static func tier(of positions: [Int], in text: MatchText) -> MatchTier {
        let starts = text.starts
        if isTogether(positions) {
            if positions[0] == 0 { return positions.count == text.lower.count ? .exact : .prefix }
            return starts[positions[0]] ? .word : .inside
        }

        // Every letter at the start of a word, the first at the first word: the word's initials.
        let isInitials = positions.allSatisfy { starts[$0] } && positions[0] == starts.firstIndex(of: true)
        return isInitials ? .word : .spread
    }

    private static func isTogether(_ positions: [Int]) -> Bool {
        positions.indices.allSatisfy { index in index == 0 || positions[index] == positions[index - 1] + 1 }
    }

    // `typed` is lower case. A bare consonant finds a syllable it starts.
    private static func isSame(_ letter: Unicode.Scalar, _ typed: Unicode.Scalar) -> Bool {
        letter == typed || (Hangul.isJamo(typed) && Hangul.isSyllable(letter) && Hangul.initial(of: letter) == typed)
    }
}
