//
//  FilesDropTargets.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The views of a surface's content that take files dropped on them, in the order its views list them.
struct FilesDropTargets: PreferenceKey {
    // MARK: - Property
    static var defaultValue: [FilesDropTarget] { [] }

    // MARK: - Public
    static func reduce(value: inout [FilesDropTarget], nextValue: () -> [FilesDropTarget]) {
        value.append(contentsOf: nextValue())
    }
}
