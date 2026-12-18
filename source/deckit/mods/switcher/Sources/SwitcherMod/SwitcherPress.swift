//
//  SwitcherPress.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import SwiftUI
import DeckitKit

// The commands to the next app and the one before: the first press reads the apps open, in the order they were last
// in front, and begins a switch; each later one moves the pick. Held past the hold, the row shows; let go, the pick
// opens. A press while the main window is open begins none.
@MainActor
final class SwitcherPress {
    // MARK: - Property
    private let shell: ShellHandle
    private let isBusy: () -> Bool
    private let model = SwitcherApps()
    private let board = SwitcherRowBoard()
    private var window: WindowHandle?
    private var switches = 0

    // MARK: - Initializer
    init(shell: ShellHandle, isBusy: @escaping () -> Bool) {
        self.shell = shell
        self.isBusy = isBusy
        board.onChoose = { [weak self] index in self?.go(self?.model.choose(index)) }
        board.onPoint = { [weak self] index in self?.point(index) }
        board.onCancel = { [weak self] in self?.go(self?.model.cancel()) }
    }

    // MARK: - Public
    func press(back: Bool, released: CommandPress) async throws {
        guard model.state == nil else {
            model.step(back: back)
            board.at = model.state?.at ?? 0
            return
        }
        guard !isBusy() else { return }
        switches += 1
        let mine = switches
        let listed = try await shell.mods.list()
        let recent = try await shell.mods.recent()
        let open = listed.filter(\.open)
        let ids = recent.filter { id in open.contains { $0.id == id } }
            + open.map(\.id).filter { !recent.contains($0) }
        guard mine == switches, model.begin(ids, back: back) else { return }
        board.apps = ids.compactMap { id in open.first { $0.id == id } }
        board.at = model.state?.at ?? 0
        Task { [weak self] in
            try? await Task.sleep(for: SwitcherApps.hold)
            guard let self, mine == switches, model.held() else { return }
            await showRow()
        }
        Task { [weak self] in
            await released.released()
            guard let self, mine == switches else { return }
            go(model.release())
        }
    }

    func end() {
        switches += 1
        _ = model.cancel()
        closeRow()
    }

    // MARK: - Private
    private func point(_ index: Int) {
        model.point(index)
        board.at = model.state?.at ?? board.at
    }

    private func go(_ ended: SwitcherSwitchEnd?) {
        guard let ended else { return }
        switches += 1
        closeRow()
        guard let open = ended.open else { return }
        Task {
            do {
                try await shell.mods.open(open)
            } catch {
                FileHandle.standardError.write(Data("[switcher] \(open) did not open: \(error)\n".utf8))
            }
        }
    }

    private func showRow() async {
        let options = WindowOptions(
            name: "apps",
            level: "overlay",
            width: SwitcherRowView.width(board.apps.count) + DeckitToken.floatRoom * 2,
            height: DeckitModal<EmptyView>.windowHeight(card: SwitcherRowView.cell + SwitcherRowView.inset * 2),
            content: .view(AnyView(SwitcherRowView(board: board)))
        )
        guard let opened = try? await shell.windows.open(options) else { return }
        guard model.state != nil else {
            try? opened.close()
            return
        }
        window = opened
        opened.onEvent = { [weak self] event in
            if event == .didResignKey { self?.go(self?.model.cancel()) }
        }
        opened.onClosed = { [weak self, weak opened] in
            guard let self, window === opened else { return }
            window = nil
            go(model.cancel())
        }
    }

    private func closeRow() {
        let closing = window
        window = nil
        try? closing?.close()
    }
}
