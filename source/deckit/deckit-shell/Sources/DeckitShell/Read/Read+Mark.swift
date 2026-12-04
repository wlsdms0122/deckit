//
//  Read+Mark.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation

// The mark: one count for the desktop. It goes up as a line of the desktop, or a part of a window's dialog, reads
// otherwise for some seat, a pointer's place apart, and as a document a window shows tells that what it shows changed.
extension Read {
    // A desktop line a seat read: its text and the marks it was first read at and last changed at.
    struct Track {
        var text: String
        let born: Int
        var at: Int
    }

    // A document a reader told of: its page, the mark and the reader's count it was first read at, and the last
    // `kept` marks it changed at, each with its count.
    struct Noted {
        weak var page: (any ReadPage)?
        let born: Int
        let first: Int
        var pairs: [(mark: Int, count: Int)]
    }

    // MARK: - Property
    // How many of the marks a document changed at are kept with its count.
    static let kept = 256

    // MARK: - Public
    // The desktop changed: it is settled once as this turn of the main actor ends.
    func changed() {
        guard !settling else { return }
        settling = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            let names = await self.names()
            settling = false
            settle(names)
        }
    }

    // The desktop's lines are held against what each seat read last; `names` the name of each mod, by its id.
    func settle(_ names: [String: String]) {
        documents = documents.filter { _, noted in noted.page.map(shown) ?? false }
        let seen = Dictionary(
            desktop.seatsRead.map { seat in (seat.id, linesOf(desktopOf(seat.id, names: names), held: true)) }
        ) { first, _ in first }
        for seat in tracks.keys where seen[seat] == nil {
            tracks[seat] = nil
            gone[seat] = nil
        }
        let differs = seen.contains { seat, lines in
            guard let track = tracks[seat], track.count == lines.count else { return true }
            return lines.contains { ref, text in track[ref]?.text != text }
        }
        guard differs else { return }
        raise()
        for (seat, lines) in seen {
            var track = tracks[seat] ?? [:]
            for ref in track.keys where lines[ref] == nil {
                track[ref] = nil
                went(seat, ref)
            }
            for (ref, text) in lines {
                if track[ref] == nil {
                    track[ref] = Track(text: text, born: mark, at: mark)
                } else if track[ref]?.text != text {
                    track[ref]?.text = text
                    track[ref]?.at = mark
                }
            }
            tracks[seat] = track
        }
    }

    func raise() {
        mark += 1
    }

    func went(_ seat: String?, _ ref: String) {
        gone[seat, default: [:]][ref] = mark
    }

    // The document `document` of `page` is at `count`, as its reader told: the mark goes up where that is news, and
    // the pair is kept. A page that shows another document than it did lost the one before.
    func noted(_ page: any ReadPage, _ document: Int, _ count: Int) {
        let had = numbers.object(forKey: page)?.intValue
        if let had, had > document { return }
        numbers.setObject(NSNumber(value: document), forKey: page)
        if let last = documents[document]?.pairs.last, last.count >= count { return }
        raise()
        if let had, had != document { documents[had] = nil }
        var noted = documents[document] ?? Noted(page: page, born: mark, first: count, pairs: [])
        noted.pairs.append((mark, count))
        if noted.pairs.count > Self.kept { noted.pairs.removeFirst() }
        documents[document] = noted
    }
}
