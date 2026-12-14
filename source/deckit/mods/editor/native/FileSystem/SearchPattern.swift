//
//  SearchPattern.swift
//  FileSystem
//
//  Created by JSilver on 12/7/26.
//

import Foundation
import DeckitKit

// What a workspace search's query means as a pattern, the one the search reads and the page's Replace all shares as
// `{ source, flags }`. A whole word is bounded by the letters, marks, digits and `_` of any script.
struct SearchPattern {
    // MARK: - Property
    private static let word = "[\\p{L}\\p{M}\\p{N}_]"
    private static let special = Set(".*+?^${}()|[]\\")

    let source: String
    let caseSensitive: Bool

    var value: Value {
        .object(["source": .string(source), "flags": .string(caseSensitive ? "u" : "iu")])
    }

    // MARK: - Initializer
    init(_ text: String, regex: Bool, caseSensitive: Bool, word: Bool) {
        var source = regex ? text : String(text.flatMap { Self.special.contains($0) ? ["\\", $0] : [$0] })
        if word {
            source = "(?<!\(Self.word))(?:\(source))(?!\(Self.word))"
        }
        self.source = source
        self.caseSensitive = caseSensitive
    }

    // MARK: - Public
    func expression() throws -> NSRegularExpression {
        do {
            return try NSRegularExpression(pattern: source, options: caseSensitive ? [] : [.caseInsensitive])
        } catch {
            throw ModuleError("Invalid regular expression: /\(source)/")
        }
    }

    // MARK: - Private
}
