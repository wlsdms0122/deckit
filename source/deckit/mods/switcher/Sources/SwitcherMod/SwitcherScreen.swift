//
//  SwitcherScreen.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import SwiftUI
import DeckitKit

// The main window, over the app in front: the list of apps and actions, opened by `show`, put away as it loses the
// key or one is picked. A picked app opens, a picked action runs, one that opens a list shows what its mod answers in
// it until Escape leaves it, and an app's menu quits it. An action whose run is under way is not run again.
@MainActor
final class SwitcherScreen {
    // MARK: - Property
    static let width = 560.0
    static let tallest = 420.0

    private let shell: ShellHandle
    private let deckit: DeckitHandle
    private let given: SwitcherGiven
    private let commands: () -> Value?
    private let board = SwitcherBoard()
    private var window: WindowHandle?
    private var isOpening = false
    private var apps: [ShellApp] = []
    private var recent: [String] = []
    private var actions: [SwitcherAction] = []
    private var now: [SwitcherAction] = []
    private var inside: SwitcherAction?
    // How many times the list opened, which tells a run whether the list it was picked in is still open.
    private var openings = 0
    private var searched: [SwitcherAction] = []
    private var searchedQuery = ""
    private var unheard: Off?

    var isOpen: Bool {
        window != nil || isOpening
    }

    // MARK: - Initializer
    init(shell: ShellHandle, deckit: DeckitHandle, given: SwitcherGiven, commands: @escaping () -> Value?) {
        self.shell = shell
        self.deckit = deckit
        self.given = given
        self.commands = commands
        board.onQuery = { [weak self] query in self?.search(query) }
        board.onPick = { [weak self] item in self?.pick(item) }
        board.onQuit = { [weak self] item in self?.quit(item) }
        board.onHeight = { [weak self] height in self?.resize(height) }
        board.onClose = { [weak self] in self?.close() }
    }

    // MARK: - Public
    func show() async throws {
        guard !isOpen else { return }
        isOpening = true
        defer { isOpening = false }
        inside = nil
        openings += 1
        board.marks = SwitcherMarks()
        board.text = ""
        board.active = nil
        await read()
        let room = DeckitToken.floatRoom
        let options = WindowOptions(
            name: "main",
            level: "overlay",
            width: Self.width + room * 2,
            height: DeckitModal<EmptyView>.windowHeight(card: Self.tallest),
            content: .view(AnyView(SwitcherView(board: board)))
        )
        let opened = try await shell.windows.open(options)
        window = opened
        opened.onEvent = { [weak self] event in
            if event == .didResignKey { self?.putAway() }
        }
        opened.onClosed = { [weak self, weak opened] in
            guard let self, window === opened else { return }
            window = nil
            end()
        }
        unheard = try? await shell.mods.onChange { [weak self] in
            Task { await self?.read() }
        }
    }

    func toggle() async throws {
        if window != nil {
            putAway()
        } else {
            try await show()
        }
    }

    func putAway() {
        let closing = window
        window = nil
        end()
        try? closing?.close()
    }

    // MARK: - Private
    private func end() {
        unheard?()
        unheard = nil
    }

    private func read() async {
        apps = (try? await shell.mods.list()) ?? []
        recent = (try? await shell.mods.recent()) ?? []
        actions = await given.actions() + declared()
        now = await given.now()
        relist()
    }

    private func declared() async -> [SwitcherAction] {
        guard let handed = try? await deckit.exports.contributions(SwitcherOwner.actions) else { return [] }
        return handed.compactMap { SwitcherAction.declared($0.entry, of: $0.credential.mod) }
    }

    private func search(_ query: String) {
        board.marks.forgetSettled()
        relist()
        board.active = SwitcherList.picked(board.items, query: query)
        let within = inside
        Task {
            let answered = await given.searched(query, within: within)
            guard board.text == query, inside == within else { return }
            searched = answered
            searchedQuery = query
            // What a mod answers moves the pick only where the person has not moved it.
            let unmoved = board.active == SwitcherList.picked(board.items, query: query)
            relist()
            if unmoved {
                board.active = SwitcherList.picked(board.items, query: query)
            }
        }
    }

    private func relist() {
        board.icons = Dictionary(apps.map { ($0.id, $0.icon) }) { first, _ in first }
        board.items = SwitcherList.items(
            apps: apps,
            recent: recent,
            actions: actions,
            searched: searchedQuery == board.text ? searched : [],
            now: now,
            inside: inside,
            query: board.text
        )
        if !board.items.contains(where: { $0.id == board.active && $0.isActionable }) {
            board.active = board.items.first(where: \.isActionable)?.id
        }
    }

    private func resize(_ height: Double) {
        let room = DeckitToken.floatRoom
        try? window?.resize(width: Self.width + room * 2, height: DeckitModal<EmptyView>.windowHeight(card: height))
    }

    private func pick(_ item: SwitcherItem) {
        guard SwitcherList.pickable(item, running: board.marks.running) else { return }
        guard let action = item.action else { return open(item) }
        if action.opens {
            return enter(action)
        }
        // The list stays: the run's row shows it running, then done or failed, with what it said under the list.
        let opening = openings
        board.marks.mark(action, .running)
        Task {
            var said: SwitcherSaid?
            do {
                if case let .string(left) = try await run(action), !left.isEmpty {
                    said = SwitcherSaid(text: left, isAlert: false)
                }
            } catch {
                said = SwitcherSaid(text: "\(error)", isAlert: true)
            }
            guard window != nil, openings == opening else {
                if let said, said.isAlert {
                    Self.say("\(item.label) did not run: \(said.text)")
                }
                return
            }
            board.marks.end(action, saying: said)
        }
    }

    // Opens the app of `item`, which takes the keyboard from the list, so the list goes.
    private func open(_ item: SwitcherItem) {
        guard let app = item.app else { return }
        putAway()
        Task {
            do {
                try await shell.mods.open(app.id)
            } catch {
                Self.say("\(item.label) did not open: \(error)")
            }
        }
    }

    // Shows what the mod of `action` answers inside it, from nothing typed.
    private func enter(_ action: SwitcherAction) {
        inside = action
        searched = []
        searchedQuery = ""
        board.placeholder = "Search \(action.label)"
        if board.text.isEmpty {
            search("")
        } else {
            board.text = ""
        }
    }

    // Leaves the list an action opened, or puts the Switcher away where none is open.
    private func close() {
        guard inside != nil else { return putAway() }
        inside = nil
        board.placeholder = SwitcherBoard.placeholder
        if board.text.isEmpty {
            search("")
        } else {
            board.text = ""
        }
    }

    private func run(_ action: SwitcherAction) async throws -> Value {
        guard !action.command.isEmpty else { return try await given.run(action) }
        guard case let .function(run)? = commands()?.member("run") else {
            throw DeckitError("no mod runs commands now")
        }
        return try await run.call([.string(action.mod), .string(action.command), action.args])
    }

    private func quit(_ item: SwitcherItem) {
        guard let app = item.app else { return }
        Task {
            do {
                try await shell.mods.quit(app.id)
            } catch {
                Self.say("\(app.id) did not quit: \(error)")
            }
        }
    }

    private static func say(_ said: String) {
        FileHandle.standardError.write(Data("[switcher] \(said)\n".utf8))
    }
}
