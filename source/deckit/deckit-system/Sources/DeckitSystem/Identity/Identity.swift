//
//  Identity.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// Which page is which mod's, or which runs none. Only main makes the pages, so who sent a message is known by the page
// it came from, never by what the message says; a page keeps that identity for as long as it is.
@MainActor
public final class Identity {
    // MARK: - Property
    private struct Entry {
        let page: any Page
        let mod: PageMod?
        let name: String?
        // What the current document set up, undone once as it ends.
        var undos: [Int: (PageEnding) -> Void] = [:]
        // What hears every end of every document of the page.
        var watchers: [(PageEnding) -> Void] = []
    }

    private var entries: [ObjectIdentifier: Entry] = [:]
    private var pages: [String: ObjectIdentifier] = [:]
    private var sequence = 0

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    // `page` runs `mod`, from now until it is destroyed.
    public func add(_ page: any Page, mod: PageMod) {
        entries[ObjectIdentifier(page)] = Entry(page: page, mod: mod, name: nil)
        pages[mod.id] = ObjectIdentifier(page)
    }

    // `page` runs no mod and was made by the name `name`.
    public func add(_ page: any Page, name: String) {
        entries[ObjectIdentifier(page)] = Entry(page: page, mod: nil, name: name)
    }

    // The mod a page runs, or nil for one that runs none.
    public func mod(of page: any Page) -> PageMod? {
        entries[ObjectIdentifier(page)]?.mod
    }

    // The mod that sent this: refused at call for a page that runs none.
    public func mod(from page: any Page) throws -> PageMod {
        guard let mod = mod(of: page) else { throw CallError("only a mod asks this", kind: "REFUSED", stage: "call") }
        return mod
    }

    // The name of a page that runs no mod, or nil.
    public func name(of page: any Page) -> String? {
        entries[ObjectIdentifier(page)]?.name
    }

    public func page(of mod: String) -> (any Page)? {
        pages[mod].flatMap { identifier in entries[identifier]?.page }
    }

    // What the page's current document set up lasts as long as the document: `undo(ending)` is called once, as it is
    // replaced, its process ends or the page is destroyed. Answers what drops `undo` uncalled.
    @discardableResult
    public func whenEnds(_ page: any Page, undo: @escaping (PageEnding) -> Void) -> () -> Void {
        let identifier = ObjectIdentifier(page)
        guard entries[identifier] != nil else { return {} }
        sequence += 1
        let key = sequence
        entries[identifier]?.undos[key] = undo

        return { [weak self] in self?.entries[identifier]?.undos[key] = nil }
    }

    // `watcher(ending)` hears every end of the page's documents, and that it did not load.
    public func watch(_ page: any Page, watcher: @escaping (PageEnding) -> Void) {
        entries[ObjectIdentifier(page)]?.watchers.append(watcher)
    }

    // The page's document ended: what it set up is undone, and a page destroyed is known no more.
    func end(_ page: any Page, ending: PageEnding) {
        let identifier = ObjectIdentifier(page)
        guard let entry = entries[identifier] else { return }
        if ending == .destroyed {
            entries[identifier] = nil
            if let mod = entry.mod, pages[mod.id] == identifier { pages[mod.id] = nil }
        }
        if ending.endsDocument {
            entries[identifier]?.undos = [:]
            let undos = entry.undos.sorted { first, second in first.key < second.key }
            for (_, undo) in undos { undo(ending) }
        }
        for watcher in entry.watchers { watcher(ending) }
    }

    // MARK: - Private
}
