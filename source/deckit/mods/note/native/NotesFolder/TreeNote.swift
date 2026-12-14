//
//  TreeNote.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import DeckitKit

struct TreeNote {
    // MARK: - Property
    let name: String
    let path: String
    let mtime: Double

    var value: Value {
        .object(["name": .string(name), "path": .string(path), "mtime": .number(mtime)])
    }
}
