//
//  NotesWalk.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// The visible folders and notes under a folder, depth first in each folder's own order, folders at most 16 deep.
// Symbolic links are left alone. `visit` answers false to stop the whole walk.
enum NotesWalk {
    static let depthLimit = 16

    @discardableResult
    static func walk(_ folder: String, _ depth: Int = 0, _ visit: (String, FolderEntry, Bool) -> Bool) -> Bool {
        guard let entries = try? FolderEntry.read(folder) else { return true }
        for entry in entries {
            guard let isFolder = kind(entry, depth) else { continue }
            let full = (folder as NSString).appendingPathComponent(entry.name)
            guard visit(full, entry, isFolder) else { return false }
            if isFolder, !walk(full, depth + 1, visit) { return false }
        }
        return true
    }

    // True for a folder walked into, false for a note, nil for what is left out.
    static func kind(_ entry: FolderEntry, _ depth: Int) -> Bool? {
        guard NoteName.isVisible(entry.name) else { return nil }
        if entry.isFolder, depth < depthLimit { return true }
        if entry.isFile, NoteName.isNote(entry.name) { return false }
        return nil
    }
}
