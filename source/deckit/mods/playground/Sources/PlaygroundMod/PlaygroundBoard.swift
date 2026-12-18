//
//  PlaygroundBoard.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import Observation
import DeckitKit

// What the window shows: the search's `query`, the groups it finds and the part `picked`, which stays picked while a
// search hides it.
@MainActor
@Observable
final class PlaygroundBoard {
    // MARK: - Property
    var query = ""
    var picked: String? = PlaygroundCatalogue.parts.first?.id
    // The shell's keys the key cell records through, none where no shell is attached.
    let keys: ShellKeys?
    // The shell's files the drop target asks its dropped paths of, none where no shell is attached.
    let files: ShellFiles?
    // The page the web view lays, none where no shell or web engine is there.
    let page: PlaygroundPage?

    var shelves: [PlaygroundShelf] {
        PlaygroundCatalogue.shelves(PlaygroundCatalogue.search(query))
    }

    var part: PlaygroundPart? {
        picked.flatMap { PlaygroundCatalogue.part($0) }
    }

    // MARK: - Initializer
    init(keys: ShellKeys? = nil, files: ShellFiles? = nil, page: PlaygroundPage? = nil) {
        self.keys = keys
        self.files = files
        self.page = page
    }

    // MARK: - Public
    // Picks the first part the search finds, as Return in the search does; nothing where it finds none.
    func pickFirst() {
        guard let first = shelves.first?.parts.first else { return }
        picked = first.id
    }
}
