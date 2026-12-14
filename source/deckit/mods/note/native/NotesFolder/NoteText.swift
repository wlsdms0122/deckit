//
//  NoteText.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// A note's text as the view edits it: "\n" breaks and no byte-order mark, both put back on write. CRLF only when every
// break is one, so mixed endings are written back as "\n". `torn`: a backup from a save that stopped partway exists. A
// torn file may be cut inside a character, so it decodes leniently.
struct NoteText: Sendable {
    // MARK: - Property
    static let mark = "\u{FEFF}"
    private static let limit: Int64 = 5 * 1024 * 1024
    private static let carriageReturn = UInt8(ascii: "\r")
    private static let lineFeed = UInt8(ascii: "\n")

    let text: String
    let mtime: Double
    let birth: Double
    let bom: Bool
    let eol: String
    let torn: Bool

    var value: Value {
        .object([
            "text": .string(text),
            "mtime": .number(mtime),
            "birth": .number(birth),
            "bom": .bool(bom),
            "eol": .string(eol),
            "torn": .bool(torn)
        ])
    }

    // MARK: - Public
    static func read(_ full: String) throws -> NoteText {
        guard let status = NoteStatus.of(full) else {
            let failure = NoteFailure.last()
            if failure.code == .ENOENT { throw ModuleError(kind: "GONE", "the note is no longer there") }
            throw failure
        }
        if status.size > limit { throw ModuleError(kind: "TOO_BIG", "this note is larger than 5 MB") }
        let torn = NoteStatus.exists(NoteBackup.path(full, status.inode))
        let bytes = try Data(contentsOf: URL(fileURLWithPath: full))
        if !torn, String(data: bytes, encoding: .utf8) == nil {
            throw ModuleError(kind: "NOT_TEXT", "this file is not UTF-8 text")
        }
        var text = String(decoding: bytes, as: UTF8.self)
        let bom = text.unicodeScalars.first == "\u{FEFF}"
        if bom {
            text = String(text.unicodeScalars.dropFirst())
        }
        let units = Array(text.utf8)
        return NoteText(
            text: String(decoding: lineFeeds(units), as: UTF8.self),
            mtime: status.mtime,
            birth: status.birth,
            bom: bom,
            eol: isCRLF(units) ? "\r\n" : "\n",
            torn: torn
        )
    }

    // MARK: - Private
    private static func isCRLF(_ units: [UInt8]) -> Bool {
        var pairs = 0
        for (index, unit) in units.enumerated() {
            let next = index + 1 < units.count ? units[index + 1] : nil
            let previous = index > 0 ? units[index - 1] : nil
            if unit == carriageReturn {
                guard next == lineFeed else { return false }
                pairs += 1
            } else if unit == lineFeed, previous != carriageReturn {
                return false
            }
        }
        return pairs > 0
    }

    // Each "\r\n" and lone "\r" becomes "\n".
    private static func lineFeeds(_ units: [UInt8]) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(units.count)
        for (index, unit) in units.enumerated() {
            if unit == carriageReturn {
                if index + 1 < units.count, units[index + 1] == lineFeed { continue }
                out.append(lineFeed)
            } else {
                out.append(unit)
            }
        }
        return out
    }
}
