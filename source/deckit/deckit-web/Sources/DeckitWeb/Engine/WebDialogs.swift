//
//  WebDialogs.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitSystem

// What hands deckit every page's dialog: the machine's pages' through `machine`, and the web pages' (WebTab) as each
// asks one (`ask`) and closes (`ended`).
@MainActor
public final class WebDialogs: MachineDialogs {
    // MARK: - Property
    private let machine: any MachineDialogs
    private var answer: (@MainActor (any Page, PageDialog) async -> JSONValue?)?
    private var watchers: [Int: (page: ObjectIdentifier, ended: @MainActor () -> Void)] = [:]
    private var sequence = 0

    // MARK: - Initializer
    init(machine: any MachineDialogs) {
        self.machine = machine
    }

    // MARK: - Public
    public func dialogs(_ answer: @escaping @MainActor (any Page, PageDialog) async -> JSONValue?) {
        self.answer = answer
        machine.dialogs(answer)
    }

    public func watch(_ page: any Page, ended: @escaping @MainActor () -> Void) -> @MainActor () -> Void {
        guard page is WebTab else { return machine.watch(page, ended: ended) }
        sequence += 1
        let key = sequence
        watchers[key] = (ObjectIdentifier(page), ended)

        return { [weak self] in self?.watchers[key] = nil }
    }

    // The web page `tab` asks `dialog` and waits on its reply; refused where nothing was handed.
    func ask(_ tab: WebTab, _ dialog: PageDialog) async -> JSONValue? {
        await answer?(tab, dialog)
    }

    // The web page `tab` closed.
    func ended(_ tab: WebTab) {
        for (_, watcher) in watchers where watcher.page == ObjectIdentifier(tab) { watcher.ended() }
    }
}
