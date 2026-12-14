//
//  NoteBackup.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// A note's last whole version, kept beside it while it is written. Named by inode as well as name: a note written in
// place keeps its inode, so the backup follows a rename here, and one left by a rename elsewhere never attaches to a
// new note of that name.
enum NoteBackup {
    static func path(_ full: String, _ inode: UInt64) -> String {
        let folder = (full as NSString).deletingLastPathComponent as NSString
        return folder.appendingPathComponent(".\(NoteName.last(full)).\(inode).deckit-backup")
    }

    static func keep(_ full: String, _ backup: String) throws {
        do {
            let descriptor = open(backup, O_WRONLY | O_CREAT | O_TRUNC, 0o666)
            guard descriptor >= 0 else { throw NoteFailure.last() }
            defer { close(descriptor) }
            try put(descriptor, Data(contentsOf: URL(fileURLWithPath: full)), truncating: false)
        } catch {
            unlink(backup)
            throw ModuleError(
                kind: "NO_ROOM",
                "the note was not changed: there is no room to keep its last version while saving"
                    + " (\(NoteFailure.code(error)))"
            )
        }
    }

    // The backup is named after the note, so it moves with it or the note stops being torn.
    static func carry(_ from: String, _ to: String) throws {
        guard let status = NoteStatus.of(to), NoteStatus.exists(path(from, status.inode)) else { return }
        guard rename(path(from, status.inode), path(to, status.inode)) == 0 else { throw NoteFailure.last() }
    }

    // Every byte is written, then flushed: on a full disk a write can return a short count without failing.
    static func put(_ descriptor: Int32, _ bytes: Data, truncating: Bool = true) throws {
        if truncating, ftruncate(descriptor, 0) != 0 { throw NoteFailure.last() }
        try bytes.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let count = pwrite(
                    descriptor,
                    buffer.baseAddress?.advanced(by: offset),
                    buffer.count - offset,
                    off_t(offset)
                )
                guard count > 0 else { throw count < 0 ? NoteFailure.last() : POSIXError(.EIO) }
                offset += count
            }
        }
        guard fsync(descriptor) == 0 else { throw NoteFailure.last() }
    }
}
