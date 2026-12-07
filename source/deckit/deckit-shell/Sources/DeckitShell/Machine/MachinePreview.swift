//
//  MachinePreview.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The machine's preview of a file, one at a time.
@MainActor
public protocol MachinePreview: AnyObject {
    // Shows the file at `path`, titled `title`, in place of the one shown.
    func preview(file path: String, title: String)
    func closePreview()
}
