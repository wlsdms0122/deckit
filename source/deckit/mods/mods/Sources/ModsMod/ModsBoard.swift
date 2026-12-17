//
//  ModsBoard.swift
//  ModsMod
//
//  Created by JSilver on 12/17/26.
//

import Observation
import DeckitKit

// What Mods' window shows: the mods as the shell last listed them, the query, why they could not be listed, the toast
// of a mod that did not open, and what a press does.
@MainActor
@Observable
final class ModsBoard {
    // MARK: - Property
    var listed: [ShellApp] = []
    var query = ""
    var failure: String?
    var toast: String?
    @ObservationIgnored var onOpen: ((String) -> Void)?
    @ObservationIgnored var onRetry: (() -> Void)?

    // The mods the query finds, best first.
    var shown: [ShellApp] { ModsSearch.search(listed, query) }

    // MARK: - Public
    func open(_ id: String) {
        onOpen?(id)
    }

    func retry() {
        onRetry?()
    }

    // The first mod found, opened as the field is submitted.
    func openFirst() {
        guard let first = shown.first else { return }
        open(first.id)
    }
}
