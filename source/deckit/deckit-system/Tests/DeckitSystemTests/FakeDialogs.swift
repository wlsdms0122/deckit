//
//  FakeDialogs.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitSystem

// What hands deckit the pages' dialogs as a test stands it in: the test asks a dialog for a page (`ask`) and ends a
// page's document (`end`); `watching` counts the watches not stopped.
@MainActor
final class FakeDialogs: MachineDialogs {
    // MARK: - Property
    private var answer: (@MainActor (any Page, PageDialog) async -> JSONValue?)?
    private var watchers: [Int: (page: ObjectIdentifier, ended: @MainActor () -> Void)] = [:]
    private var sequence = 0
    var watching: Int { watchers.count }

    // MARK: - Initializer
    init() {}

    // MARK: - Lifecycle
    func dialogs(_ answer: @escaping @MainActor (any Page, PageDialog) async -> JSONValue?) {
        self.answer = answer
    }

    func watch(_ page: any Page, ended: @escaping @MainActor () -> Void) -> @MainActor () -> Void {
        sequence += 1
        let key = sequence
        watchers[key] = (ObjectIdentifier(page), ended)

        return { [weak self] in self?.watchers[key] = nil }
    }

    // MARK: - Public
    // The page asks `dialog` and waits on its reply; refused where nothing was handed.
    func ask(_ page: any Page, _ dialog: PageDialog) async -> JSONValue? {
        await answer?(page, dialog)
    }

    // The page's document ended.
    func end(_ page: any Page) {
        for (_, watcher) in watchers where watcher.page == ObjectIdentifier(page) { watcher.ended() }
    }
}
