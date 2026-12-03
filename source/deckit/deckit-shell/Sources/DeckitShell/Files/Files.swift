//
//  Files.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire
import DeckitSystem

// The person's files shown to them outside the app, for any mod's page: the folders they choose in a dialog of the
// machine's `folders`, and an absolute path shown where it lies by the machine's `reveal`.
@MainActor
final class Files {
    // MARK: - Property
    private let folders: any MachineFolders
    private let reveal: any MachineReveal

    // MARK: - Initializer
    init(folders: any MachineFolders, reveal: any MachineReveal) {
        self.folders = folders
        self.reveal = reveal
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        try channels.answer(Channels.ShellFiles.chooseFolders) { [folders] payload, _ in
            let chosen = await folders.chooseFolders(
                title: payload["title"]?.string ?? "",
                button: "Choose",
                message: payload["message"]?.string ?? "",
                multiple: payload["multiple"] == .bool(true)
            )
            return .array(chosen.map(JSONValue.string))
        }
        // A path that is not absolute names no file, and nothing is shown.
        try channels.answer(Channels.ShellFiles.reveal) { [reveal] payload, _ in
            if let path = payload["path"]?.string, path.hasPrefix("/") { reveal.reveal(path) }
            return .null
        }
    }

    // MARK: - Private
}
