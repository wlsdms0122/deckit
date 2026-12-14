//
//  TreeFolder.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// A folder of the tree with its folders and notes by name, numbers in names by value, case and accents aside.
// `count` is its own notes, not those of its folders.
struct TreeFolder {
    // MARK: - Property
    let name: String
    let path: String
    var folders: [TreeFolder] = []
    var notes: [TreeNote] = []

    var value: Value {
        .object([
            "name": .string(name),
            "path": .string(path),
            "folders": .array(Self.sorted(folders, \.name).map(\.value)),
            "notes": .array(Self.sorted(notes, \.name).map(\.value)),
            "count": .number(Double(notes.count))
        ])
    }

    // MARK: - Public
    static func read(_ root: String, _ full: String, _ depth: Int = 0) -> TreeFolder {
        var folder = TreeFolder(
            name: full == root ? "" : NoteName.last(full),
            path: NoteName.relative(root, full)
        )
        for entry in (try? FolderEntry.read(full)) ?? [] {
            guard let isFolder = NotesWalk.kind(entry, depth) else { continue }
            let child = (full as NSString).appendingPathComponent(entry.name)
            if isFolder {
                folder.folders.append(read(root, child, depth + 1))
            } else {
                let note = TreeNote(
                    name: NoteName.title(entry.name),
                    path: NoteName.relative(root, child),
                    mtime: NoteStatus.of(child)?.mtime ?? 0
                )
                folder.notes.append(note)
            }
        }
        return folder
    }

    // MARK: - Private
    // Stable: names that compare equal keep the folder's order.
    private static func sorted<Item>(_ items: [Item], _ name: KeyPath<Item, String>) -> [Item] {
        items.enumerated()
            .sorted { one, other in
                switch one.element[keyPath: name].compare(
                    other.element[keyPath: name],
                    options: [.caseInsensitive, .diacriticInsensitive, .numeric],
                    range: nil,
                    locale: .current
                ) {
                case .orderedAscending:
                    return true

                case .orderedDescending:
                    return false

                case .orderedSame:
                    return one.offset < other.offset
                }
            }
            .map(\.element)
    }
}
