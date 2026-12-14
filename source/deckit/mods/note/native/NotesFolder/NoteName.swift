//
//  NoteName.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// The names the notes folder shows: a dot name belongs to the system or another app, and a note ends in `.md`.
enum NoteName {
    static let suffix = ".md"

    static func isVisible(_ name: String) -> Bool {
        !name.hasPrefix(".")
    }

    static func isNote(_ name: String) -> Bool {
        isVisible(name) && name.lowercased().hasSuffix(suffix)
    }

    // The name without `.md`, as it was matched by `isNote`.
    static func title(_ name: String) -> String {
        String(name.dropLast(suffix.count))
    }

    static func last(_ path: String) -> String {
        (path as NSString).lastPathComponent
    }

    static func relative(_ root: String, _ full: String) -> String {
        if full == root { return "" }
        return full.hasPrefix(root + "/") ? String(full.dropFirst(root.count + 1)) : full
    }
}
