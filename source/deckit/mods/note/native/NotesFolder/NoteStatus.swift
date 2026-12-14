//
//  NoteStatus.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// A path's status, followed through links or, as `link`, the link itself. Times are milliseconds.
struct NoteStatus: Sendable {
    // MARK: - Property
    let mtime: Double
    let birth: Double
    let inode: UInt64
    let size: Int64
    let isFile: Bool
    let isFolder: Bool

    // MARK: - Initializer
    private init(_ status: stat) {
        mtime = Self.milliseconds(status.st_mtimespec)
        birth = Self.milliseconds(status.st_birthtimespec)
        inode = UInt64(status.st_ino)
        size = Int64(status.st_size)
        isFile = status.st_mode & S_IFMT == S_IFREG
        isFolder = status.st_mode & S_IFMT == S_IFDIR
    }

    // MARK: - Public
    static func of(_ path: String) -> NoteStatus? {
        var status = stat()
        return stat(path, &status) == 0 ? NoteStatus(status) : nil
    }

    static func link(_ path: String) -> NoteStatus? {
        var status = stat()
        return lstat(path, &status) == 0 ? NoteStatus(status) : nil
    }

    static func exists(_ path: String) -> Bool {
        link(path) != nil
    }

    // MARK: - Private
    private static func milliseconds(_ time: timespec) -> Double {
        Double(time.tv_sec) * 1000 + Double(time.tv_nsec) / 1_000_000
    }
}
