//
//  FolderEntry.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// A name read from a folder, in the folder's own order, of its own kind: a link is neither a folder nor a file.
struct FolderEntry: Sendable {
    // MARK: - Property
    let name: String
    let isFolder: Bool
    let isFile: Bool

    // MARK: - Public
    static func read(_ folder: String) throws -> [FolderEntry] {
        guard let directory = opendir(folder) else { throw NoteFailure.last() }
        defer { closedir(directory) }
        var entries: [FolderEntry] = []
        while let entry = readdir(directory) {
            let name = withUnsafePointer(to: entry.pointee.d_name) { pointer in
                pointer.withMemoryRebound(to: CChar.self, capacity: Int(entry.pointee.d_namlen) + 1) {
                    String(cString: $0)
                }
            }
            guard name != ".", name != ".." else { continue }
            var kind = Int32(entry.pointee.d_type)
            if kind == DT_UNKNOWN {
                kind = NoteStatus.link((folder as NSString).appendingPathComponent(name)).map {
                    $0.isFolder ? DT_DIR : $0.isFile ? DT_REG : DT_LNK
                } ?? DT_UNKNOWN
            }
            entries.append(FolderEntry(name: name, isFolder: kind == DT_DIR, isFile: kind == DT_REG))
        }
        return entries
    }
}
