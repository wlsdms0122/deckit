//
//  ModsDrop.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The Mods section as a drop target of mod folders, where the shell's files are given: `isTargeted` while files are
// held over it, the folders dropped handed to `dropped`.
struct ModsDrop: ViewModifier {
    // MARK: - Property
    let files: ShellFiles?
    @Binding var isTargeted: Bool
    let dropped: ([String]) -> Void

    // MARK: - Public
    func body(content: Content) -> some View {
        if let files {
            content.filesDrop(
                files,
                targeted: { targeted in isTargeted = targeted },
                dropped: dropped
            )
        } else {
            content
        }
    }
}
