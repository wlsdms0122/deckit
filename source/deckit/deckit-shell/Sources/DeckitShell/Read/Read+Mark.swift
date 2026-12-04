//
//  Read+Mark.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem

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
    // How long a frame is: the seats are told that the desktop changed at most once in it.
    static let frame = Duration.milliseconds(16)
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
            desktop.seatsRead.map { seat in
                let lines = linesOf(desktopOf(seat.id, names: names), held: true)
                return (seat.id, Dictionary(lines) { _, last in last })
            }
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

    // What reads otherwise for `seat` since the mark `since`, or since the mark now: `+` a desktop line first read
    // after it, `~` one that changed after it as it reads now, and `-` the ref of what went after it. A mark the
    // desktop never had is refused STALE.
    func changes(_ seat: String, since: JSONValue?) async throws -> JSONValue {
        if let name = Routes.noCount(.object(["since": since ?? .null]), ["since"]) {
            throw Self.refusal("INVALID_ARGUMENT", "\(name) is a count, an integer of 0 or more")
        }
        let names = await self.names()
        settle(names)
        let from = since?.finite.map(Int.init) ?? mark
        if from > mark { throw Self.refusal("STALE", "the desktop never had the mark \(from): read again") }
        let track = tracks[seat] ?? [:]
        var entries = linesOf(desktopOf(seat, names: names), held: false).compactMap { ref, line -> String? in
            guard let each = track[ref], each.at > from else { return nil }
            return "\(each.born > from ? "+" : "~") \(line)"
        }
        for went in [gone[nil] ?? [:], gone[seat] ?? [:]] {
            let refs = went.filter { ref, at in at > from && track[ref] == nil }
            entries += refs.sorted { ($0.value, $0.key) < ($1.value, $1.key) }.map { ref, _ in "- \(ref)" }
        }
        let text = (["changes \(from) to \(mark)"] + entries).joined(separator: "\n")
        return .object(["text": .string(text), "mark": .number(Double(mark))])
    }

    // The mark goes up, and every seat is told it as the next frame is due.
    func raise() {
        mark += 1
        guard !telling else { return }
        telling = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.frame)
            guard let self else { return }
            telling = false
            tell(mark)
        }
    }

    func went(_ seat: String?, _ ref: String) {
        gone[seat, default: [:]][ref] = mark
    }

    // The document `document` of `page` is at `count`, as its reader told: the mark goes up where that is news, and
    // the pair is kept. A page that shows another document than it did lost the one before, which goes as a seat was
    // told of it.
    func noted(_ page: any ReadPage, _ document: Int, _ count: Int) {
        let had = numbers.object(forKey: page)?.intValue
        if let had, had > document { return }
        numbers.setObject(NSNumber(value: document), forKey: page)
        if let last = documents[document]?.pairs.last, last.count >= count { return }
        raise()
        if let had, had != document, documents.removeValue(forKey: had) != nil, let told = given[had] {
            went(nil, "document \(told)")
            (given[had], taken[told]) = (nil, nil)
        }
        var noted = documents[document] ?? Noted(page: page, born: mark, first: count, pairs: [])
        noted.pairs.append((mark, count))
        if noted.pairs.count > Self.kept { noted.pairs.removeFirst() }
        documents[document] = noted
    }
}
