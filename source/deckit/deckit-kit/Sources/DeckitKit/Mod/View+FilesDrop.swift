//
//  View+FilesDrop.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view as a window's file drop target, as the web's `shell.dropDestination`: the paths of the files dropped
    // on it, as `files` answers them for `surface`, handed to `dropped`; `targeted` told while files are held over it.
    public func filesDrop(
        _ files: ShellFiles,
        surface: String? = nil,
        targeted: @escaping (Bool) -> Void = { _ in },
        dropped: @escaping ([String]) -> Void
    ) -> some View {
        let drop = FilesDrop(
            paths: { try await files.dropped(surface: surface) },
            dropped: dropped
        )
        return modifier(FilesDropModifier(drop: drop, targeted: targeted))
    }
}
