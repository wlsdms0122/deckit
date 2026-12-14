//
//  SearchHit.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import DeckitKit

struct SearchHit: Sendable {
    // MARK: - Property
    let path: String
    let name: String
    let mtime: Double
    let inName: Bool
    let snippet: String

    var value: Value {
        .object([
            "path": .string(path),
            "name": .string(name),
            "mtime": .number(mtime),
            "inName": .bool(inName),
            "snippet": .string(snippet)
        ])
    }
}
