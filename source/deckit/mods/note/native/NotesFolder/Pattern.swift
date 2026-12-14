//
//  Pattern.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// A regular expression over the text's UTF-16, as the page's scripts index text.
struct Pattern: @unchecked Sendable {
    // MARK: - Property
    private let expression: NSRegularExpression?

    // MARK: - Initializer
    init(_ pattern: String) {
        expression = try? NSRegularExpression(pattern: pattern)
    }

    // MARK: - Public
    func matches(_ text: String) -> Bool {
        expression?.firstMatch(in: text, range: NSRange(location: 0, length: text.utf16.count)) != nil
    }

    // `template` takes `$1` for the first group.
    func replace(_ text: String, _ template: String) -> String {
        guard let expression else { return text }
        let range = NSRange(location: 0, length: text.utf16.count)
        return expression.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }

    func split(_ text: String) -> [String] {
        guard let expression else { return [text] }
        let units = Array(text.utf16)
        var parts: [String] = []
        var start = 0
        let range = NSRange(location: 0, length: units.count)
        for match in expression.matches(in: text, range: range) {
            parts.append(Self.part(units, start, match.range.location))
            start = match.range.location + match.range.length
        }
        parts.append(Self.part(units, start, units.count))
        return parts
    }

    // MARK: - Private
    private static func part(_ units: [UInt16], _ from: Int, _ to: Int) -> String {
        String(decoding: units[from..<to], as: UTF16.self)
    }
}
