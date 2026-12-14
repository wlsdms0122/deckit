//
//  NotePlace.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

// A place in the notes folder: the folder's real path and the full path the asker named under it.
struct NotePlace {
    // MARK: - Property
    let root: String
    let full: String
    let isFolder: Bool

    // MARK: - Initializer
    init(root: String, full: String, isFolder: Bool = false) {
        self.root = root
        self.full = full
        self.isFolder = isFolder
    }
}
