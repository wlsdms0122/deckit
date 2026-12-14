//
//  NotePreview.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// The first words of a note as a list shows them: fence and rule lines left out, marks stripped, the title line that
// repeats the name dropped, at most 200 UTF-16 units.
enum NotePreview {
    private static let lineBreak = Pattern("\r?\n")
    // Fence and rule lines go before marks are stripped, or "```shell" would leave "shell".
    private static let fence = Pattern("^\\s*(-{3,}|`{3,}.*|~{3,}.*)\\s*$")
    private static let lead = Pattern("^\\s{0,3}(#{1,6}\\s+|>\\s?|[-*+]\\s+\\[[ xX]\\]\\s+|[-*+]\\s+|[0-9]+[.)]\\s+)")
    private static let link = Pattern("!?\\[([^\\]]*)\\]\\([^)]*\\)")
    private static let marks = Pattern("[*_~`]+")
    private static let length = 200

    static func of(_ text: String, _ name: String) -> String {
        var lines = lineBreak.split(text)
            .filter { !fence.matches($0) }
            .map { line in
                marks.replace(link.replace(lead.replace(line, ""), "$1"), "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter { !$0.isEmpty }
        if let first = lines.first, first.lowercased() == name.lowercased() {
            lines.removeFirst()
        }
        return String(decoding: Array(lines.joined(separator: " ").utf16.prefix(length)), as: UTF16.self)
    }
}
