//
//  FilesDropTarget.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// A view that takes files dropped on it, where it is laid in its surface's content: `targeted` hears a drag of files
// come over it and leave, `dropped` the paths dropped on it. One target is the same as another of its id and frame.
struct FilesDropTarget: Equatable {
    // MARK: - Property
    let id: UUID
    let frame: CGRect
    let targeted: (Bool) -> Void
    let dropped: ([String]) -> Void

    // MARK: - Public
    static func == (lhs: FilesDropTarget, rhs: FilesDropTarget) -> Bool {
        lhs.id == rhs.id && lhs.frame == rhs.frame
    }
}
