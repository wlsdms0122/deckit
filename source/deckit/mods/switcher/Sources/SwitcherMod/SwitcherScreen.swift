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
    // What the field shows inside a list an action opened, the chip before it naming the list.
    static let insidePlaceholder = "Search…"
    // How long the list waits for the mods' Now actions before it shows without those still to come.
    static let nowWait: Duration = .milliseconds(150)

    private let shell: ShellHandle
    private let deckit: DeckitHandle
    private let given: SwitcherGiven
    private let commands: () -> Value?
    private let notifications: () -> Value?
    private let board = SwitcherBoard()
    private var window: WindowHandle?
    private var isOpening = false
    private var apps: [ShellApp] = []
    private var recent: [String] = []
    private var actions: [SwitcherAction] = []
    private var now: [SwitcherAction] = []
    // The Now actions the last read asked for.
    private var landing: SwitcherNowLanding?
    // Each app's icon by its id, those of mods with actions listed and no app shown read one by one.
    private var icons: [String: String] = [:]
    private var uses: [String: SwitcherUse] = [:]
    private var inside: SwitcherAction?
    // How many times the list opened, which tells a run whether the list it was picked in is still open.
    private var openings = 0
    private var searched: [SwitcherAction] = []
    // The query `searched` answers, nil while none answered inside the list an action opened.
    private var searchedQuery: String?
    private var held: SwitcherHeld?
    private var unheard: Off?

    var isOpen: Bool {
        window != nil || isOpening
    }

    // MARK: - Initializer
    init(
        shell: ShellHandle,
        deckit: DeckitHandle,
        given: SwitcherGiven,
        commands: @escaping () -> Value?,
        notifications: @escaping () -> Value?
    ) {
        self.shell = shell
        self.deckit = deckit
        self.given = given
        self.commands = commands
        self.notifications = notifications
        board.onQuery = { [weak self] query in self?.search(query) }
        board.onPick = { [weak self] item in self?.pick(item) }
        board.onQuit = { [weak self] item in self?.quit(item) }
        board.onOpen = { [weak self] app in self?.open(SwitcherItem.app(app)) }
        board.onTurn = { [weak self] in self?.relist() }
        board.onHold = { [weak self] held in self?.held = held }
        board.onHeight = { [weak self] height in self?.resize(height) }
        board.onClose = { [weak self] in self?.close() }
    }

    // MARK: - Public
    func show() async throws {
        guard !isOpen else { return }
        isOpening = true
        defer { isOpening = false }
        inside = nil
        board.placeholder = SwitcherBoard.placeholder
        board.scope = nil
        openings += 1
        board.marks = SwitcherMarks()
        board.text = ""
        board.active = nil
        board.cells = SwitcherCells()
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
        held = nil
        unheard?()
        unheard = nil
    }

    private func read() async {
        let landing = given.now()
        self.landing = landing
        apps = (try? await shell.mods.list()) ?? []
        recent = (try? await shell.mods.recent()) ?? []
        actions = await given.actions() + declared()
        icons = Dictionary(apps.map { ($0.id, $0.icon) }) { first, _ in first }
        for mod in Set(actions.map(\.mod)).sorted() where icons[mod] == nil {
            icons[mod] = (try? await shell.mods.icon(mod)) ?? ""
        }
        await landing.settle(within: Self.nowWait)
        guard self.landing === landing else { return }
        now = landing.actions
        // A slow mod's Now actions join the strip as they land.
        landing.onLanded = { [weak self, weak landing] in
            guard let self, let landing, self.landing === landing else { return }
            now = landing.actions
            relist()
        }
        uses = SwitcherUses.read(try? await deckit.storage.records.get(SwitcherUses.record))
        relist()
    }

    private func declared() async -> [SwitcherAction] {
        guard let handed = try? await deckit.exports.contributions(SwitcherOwner.actions) else { return [] }
        return handed.compactMap { SwitcherAction.declared($0.entry, of: $0.credential.mod) }
    }

    private func search(_ query: String) {
        board.marks.forgetSettled()
        held = nil
        relist()
        board.cells.pickFirst(query: query)
        board.active = board.cells.at == nil ? SwitcherList.picked(board.items) : nil
        let within = inside
        Task {
            let answered = await given.searched(query, within: within)
            guard board.text == query, inside == within else { return }
            searched = answered
            searchedQuery = query
            // What a mod answers moves the pick only where the person has not moved it.
            let unmoved = board.cells.at == nil && board.active == SwitcherList.picked(board.items)
            relist()
            if unmoved {
                board.active = SwitcherList.picked(board.items)
            }
            if let held, held.query == query {
                self.held = nil
                board.release(held)
            }
        }
    }

    private func relist() {
        board.icons = icons
        board.apps = SwitcherList.order(apps, by: recent)
        board.cells.lay(board.apps, query: board.text, isInside: inside != nil)
        let listed = SwitcherList.items(
            apps: apps,
            actions: actions,
            // Inside a list an action opened, its last answer stays until it answers what is typed.
            searched: searchedQuery == board.text || inside != nil ? searched : [],
            now: now,
            used: SwitcherUses.weights(uses, now: Date().timeIntervalSince1970),
            inside: inside,
            query: board.text
        )
        let row = board.cells.cells.isEmpty ? [] : [SwitcherItem.apps]
        board.items = row + (board.cells.isGrid ? [] : listed)
        board.isProvisional = inside != nil && searchedQuery != board.text
        if board.cells.at == nil, !board.items.contains(where: { $0.id == board.active && $0.isActionable }) {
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
            return enter(item)
        }
        // The list stays: the run's row shows it running, then done or failed, with what it said under the list.
        let opening = openings
        board.marks.mark(action, .running)
        if actions.contains(action) {
            remember(action)
        }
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
                    await notify(item, said.text)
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

    // Shows what the mod of the action of `item` answers inside it, from nothing typed, under the chip naming it.
    private func enter(_ item: SwitcherItem) {
        inside = item.action
        searched = []
        searchedQuery = nil
        board.placeholder = Self.insidePlaceholder
        board.scope = item.scope(modIcon: board.icons[item.action?.mod ?? ""] ?? "")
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
        board.scope = nil
        if board.text.isEmpty {
            search("")
        } else {
            board.text = ""
        }
    }

    // Counts a run of a listed action for the Recent block.
    private func remember(_ action: SwitcherAction) {
        let kept = SwitcherUses.adding(action, to: uses, now: Date().timeIntervalSince1970)
        uses = SwitcherUses.read(kept)
        Task {
            do {
                try await deckit.storage.records.set(SwitcherUses.record, kept)
            } catch {
                Self.say("the use of \(action.label) was not kept: \(error)")
            }
        }
    }

    private func run(_ action: SwitcherAction) async throws -> Value {
        guard !action.command.isEmpty else { return try await given.run(action) }
        guard case let .function(run)? = commands()?.member("run") else {
            throw DeckitError("no mod runs commands now")
        }
        return try await run.call([.string(action.mod), .string(action.command), action.args])
    }

    // Posted to deckit/notifications, with nothing to bring forward; while no owner is connected it is only logged.
    private func notify(_ item: SwitcherItem, _ why: String) async {
        do {
            guard case let .function(post)? = notifications()?.member("post") else {
                throw DeckitError("no mod shows notifications")
            }
            _ = try await post.call([.object(["title": .string(item.label), "body": .string(why)])])
        } catch {
            Self.say("\(item.label) did not run: \(why) (\(error))")
        }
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
