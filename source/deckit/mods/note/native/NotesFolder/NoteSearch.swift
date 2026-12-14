//
//  NoteSearch.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// The notes whose name or text holds every word of the query, case aside: those with every word in the name first,
// then the latest. It reads at most 5000 notes and gives at most 200 hits, and stops where it is when its task is
// cancelled.
enum NoteSearch {
    private static let notesLimit = 5000
    private static let hitsLimit = 200
    private static let spaces = Pattern("\\s+")

    static func run(_ root: String, _ query: String) -> SearchAnswer {
        let words = spaces.split(query.lowercased()).filter { !$0.isEmpty }
        guard !words.isEmpty else { return SearchAnswer(hits: [], partial: false) }
        var hits: [SearchHit] = []
        var seen = 0
        var partial = false
        NotesWalk.walk(root) { full, entry, isFolder in
            if Task.isCancelled { return false }
            if isFolder { return true }
            seen += 1
            if seen > notesLimit {
                partial = true
                return false
            }
            if let hit = hit(root, full, NoteName.title(entry.name), words) {
                hits.append(hit)
            }
            return true
        }
        hits.sort { one, other in
            one.inName != other.inName ? one.inName : one.mtime > other.mtime
        }
        return SearchAnswer(hits: Array(hits.prefix(hitsLimit)), partial: partial || hits.count > hitsLimit)
    }

    private static func hit(_ root: String, _ full: String, _ name: String, _ words: [String]) -> SearchHit? {
        guard let read = try? NoteText.read(full) else { return nil }
        let lowerName = name.lowercased()
        let lowerText = read.text.lowercased()
        let inName = words.allSatisfy { holds(lowerName, $0) }
        guard words.allSatisfy({ holds(lowerName, $0) || holds(lowerText, $0) }) else { return nil }
        let flat = spaces.replace(read.text, " ")
        let lowerFlat = flat.lowercased()
        let at = words.compactMap { offset(lowerFlat, $0) }.min()
        let snippet: String
        if let at, at >= 40 {
            let units = Array(flat.utf16)
            let slice = units[min(at - 30, units.count)..<min(at + 130, units.count)]
            snippet = "\u{2026}" + String(decoding: slice, as: UTF16.self)
        } else {
            snippet = NotePreview.of(read.text, name)
        }
        return SearchHit(
            path: NoteName.relative(root, full),
            name: name,
            mtime: read.mtime,
            inName: inName,
            snippet: snippet
        )
    }

    private static func holds(_ text: String, _ word: String) -> Bool {
        offset(text, word) != nil
    }

    // In UTF-16 units.
    private static func offset(_ text: String, _ word: String) -> Int? {
        guard let range = text.range(of: word, options: .literal) else { return nil }
        return text.utf16.distance(from: text.startIndex, to: range.lowerBound)
    }
}
