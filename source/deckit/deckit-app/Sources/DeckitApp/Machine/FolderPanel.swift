//
//  FolderPanel.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import DeckitShell

// The machine's open panel choosing folders.
@MainActor
final class FolderPanel: MachineFolders {
    // MARK: - Public
    func chooseFolders(title: String, button: String, message: String, multiple: Bool) async -> [String] {
        let panel = NSOpenPanel()
        panel.title = title
        panel.prompt = button
        panel.message = message
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = multiple
        let response = await withCheckedContinuation { continuation in
            panel.begin { response in continuation.resume(returning: response) }
        }
        guard response == .OK else { return [] }

        return panel.urls.map(\.path)
    }
}
