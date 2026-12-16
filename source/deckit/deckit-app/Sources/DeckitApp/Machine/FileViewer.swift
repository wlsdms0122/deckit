//
//  FileViewer.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import DeckitShell

// The machine's file browser, showing a file selected among its folder's.
@MainActor
final class FileViewer: MachineReveal {
    // MARK: - Public
    func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
