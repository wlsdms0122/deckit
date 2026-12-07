//
//  PageDialogs.swift
//  DeckitWeb
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem

// What hands deckit the dialogs of the mod pages it is given (ModPage.dialogs) and of the surfaces they open, as each
// asks one (`ask`) and closes (`ended`).
@MainActor
public final class PageDialogs: MachineDialogs {
    // MARK: - Property
    private var answer: (@MainActor (any Page, PageDialog) async -> JSONValue?)?
    private var watchers: [Int: (page: ObjectIdentifier, ended: @MainActor () -> Void)] = [:]
    private var sequence = 0

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    public func dialogs(_ answer: @escaping @MainActor (any Page, PageDialog) async -> JSONValue?) {
        self.answer = answer
    }

    public func watch(_ page: any Page, ended: @escaping @MainActor () -> Void) -> @MainActor () -> Void {
        sequence += 1
        let key = sequence
        watchers[key] = (ObjectIdentifier(page), ended)

        return { [weak self] in self?.watchers[key] = nil }
    }

    // The page `page` asks `dialog` and waits on its reply; refused where nothing was handed.
    func ask(_ page: any Page, _ dialog: PageDialog) async -> JSONValue? {
        await answer?(page, dialog)
    }

    // The page `page` closed.
    func ended(_ page: any Page) {
        for (_, watcher) in watchers where watcher.page == ObjectIdentifier(page) { watcher.ended() }
    }
}
