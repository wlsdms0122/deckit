//
//  StatusBarScreen.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI
import DeckitKit

// The capsule on screen: a panel window with no anchor, which the shell stands in its bar, as wide as the items laid
// and no wider than its room, closed while none is laid. It tells the shell where each item in view is, so another
// mod's view stands under its item, and lays what stands again as the items, the room and the theme change.
@MainActor
final class StatusBarScreen {
    // MARK: - Property
    static let textSize: CGFloat = 12

    private let shell: ShellHandle
    private let items: StatusBarItems
    private let commands: () -> Value?
    private let board = StatusBarBoard()
    private var window: WindowHandle?
    private var isOpening = false
    private var widths: [String: CGFloat] = [:]
    private var scroll: CGFloat = 0
    private var scrolled: [String] = []
    private var told = StatusBarLayout?.none
    private var toldAnchors: [WindowAnchorRect]?
    private var offs: [() -> Void] = []

    // MARK: - Initializer
    init(shell: ShellHandle, items: StatusBarItems, commands: @escaping () -> Value?) {
        self.shell = shell
        self.items = items
        self.commands = commands
        board.onPress = { [weak self] item in self?.press(item) }
        board.onFix = { [weak items] id, on in items?.fix(id, on: on) }
        board.onTurn = { [weak self] by in self?.turn(by) }
    }

    // MARK: - Public
    func start() {
        let theme = shell.theme.onChange { [weak self] _ in
            Task { @MainActor in self?.dressed() }
        }
        offs = [items.onChange { [weak self] in self?.lay() }, { theme() }]
        lay()
    }

    func end() {
        offs.forEach { $0() }
        offs.removeAll()
        try? window?.close()
        window = nil
    }

    // MARK: - Private
    // The items laid anew: one new to the strip is scrolled into view, and the window is opened, sized, told its
    // anchors or closed as the capsule now stands.
    private func lay() {
        let standing = items.standing()
        let font = shell.theme.look.textFont(size: Self.textSize)
        for text in standing.flatMap(Self.texts) where widths[text] == nil {
            widths[text] = Self.measured(text, in: font)
        }
        let fixed = items.fixed
        let room = window?.room?.width
        var laid = StatusBarModel.bar(standing, widths: widths, fixed: fixed, room: room, scroll: scroll)
        let inStrip = laid.items.filter { $0.region == .scrolled }.map(\.id)
        if let came = inStrip.last(where: { !scrolled.contains($0) }) {
            let to = StatusBarModel.scroll(laid, to: came)
            laid = StatusBarModel.bar(standing, widths: widths, fixed: fixed, room: room, scroll: to)
        }
        scrolled = inStrip
        scroll = laid.scroll
        board.items = Dictionary(standing.map { ($0.id, $0) }) { first, _ in first }
        board.fixed = fixed
        board.layout = laid
        guard laid.width > 0 else {
            try? window?.close()
            window = nil
            told = nil
            toldAnchors = nil
            return
        }
        guard let window else {
            open(laid)
            return
        }
        if told?.width != laid.width || told?.height != laid.height {
            try? window.resize(width: laid.width, height: laid.height)
        }
        let anchors = laid.items.compactMap { item in
            item.rect.map { WindowAnchorRect(id: item.id, rect: $0, mod: item.id) }
        }
        if anchors != toldAnchors { try? window.setAnchors(anchors) }
        told = laid
        toldAnchors = anchors
    }

    // The strip scrolled `by` further, held in its range as the items are laid anew.
    private func turn(_ by: CGFloat) {
        scroll += by
        lay()
    }

    private func open(_ laid: StatusBarLayout) {
        guard !isOpening else { return }
        isOpening = true
        Task {
            defer { isOpening = false }
            let options = WindowOptions(
                name: "bar",
                level: "panel",
                width: laid.width,
                height: laid.height,
                content: .view(AnyView(StatusBarView(board: board)))
            )
            guard let opened = try? await shell.windows.open(options) else { return }
            opened.onEvent = { [weak self] event in
                guard event == .didAppear || event == .didChangeRoom else { return }
                Task { @MainActor in self?.lay() }
            }
            opened.onClosed = { [weak self, weak opened] in
                guard let self, window === opened else { return }
                window = nil
                told = nil
                toldAnchors = nil
            }
            window = opened
            told = laid
            toldAnchors = nil
            lay()
        }
    }

    // A press runs the item's command through deckit/commands, while it is connected.
    private func press(_ item: StatusBarItem) {
        guard let command = item.command else { return }
        Task {
            do {
                guard case let .function(run)? = commands()?.member("run") else {
                    throw DeckitError("no mod runs commands now")
                }
                _ = try await run.call([.string(item.id), .string(command)])
            } catch {
                let said = "[status-bar] the command of \(item.name) did not run: \(error)\n"
                FileHandle.standardError.write(Data(said.utf8))
            }
        }
    }

    private static func texts(_ item: StatusBarItem) -> [String] {
        [item.label, item.count.map(StatusBarModel.countText) ?? ""].filter { !$0.isEmpty }
    }

    // The theme changed, its font with it: every text is measured again.
    private func dressed() {
        widths = [:]
        lay()
    }

    private static func measured(_ text: String, in font: NSFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }
}
