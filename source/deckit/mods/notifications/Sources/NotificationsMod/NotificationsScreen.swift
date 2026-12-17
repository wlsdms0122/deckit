//
//  NotificationsScreen.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import SwiftUI
import DeckitKit

// What attach puts on screen: the center, a panel under the item opened on a command, and the toasts, a view placed
// at the top right that takes no keyboard, open while it holds any.
@MainActor
final class NotificationsScreen {
    // MARK: - Property
    private let shell: ShellHandle
    private let center: NotificationsCenter
    private let board = NotificationsBoard()
    private var panel: WindowHandle?
    private var toastWindow: WindowHandle?
    private var timers: [String: Task<Void, Never>] = [:]
    private var isOpening = false
    private var isOpeningToasts = false
    private var off: () -> Void = {}
    private var undraw: () -> Void = {}

    // MARK: - Initializer
    init(shell: ShellHandle, center: NotificationsCenter) {
        self.shell = shell
        self.center = center
        board.onPress = { [weak center] id, action in center?.press(id, action: action) }
        board.onRemove = { [weak center] id in center?.remove(id) }
        board.onClear = { [weak center] in center?.clear() }
    }

    // MARK: - Public
    func start() async {
        off = center.onChange { [weak self] in self?.read() }
        undraw = center.draw(with: NotificationsDrawer(
            show: { [weak self] record in self?.showToast(record) },
            hide: { [weak self] id in self?.hideToast(id) },
            active: { [weak self] in (try? await self?.shell.active()) ?? false }
        ))
        read()
        if let apps = try? await shell.mods.list() {
            board.icons = Dictionary(apps.map { ($0.id, $0.icon) }) { first, _ in first }
        }
    }

    func toggle() async throws {
        if let panel { return try panel.toggle() }
        try await showList()
    }

    func showList() async throws {
        if let panel, !panel.isClosed { return }
        guard !isOpening else { return }
        isOpening = true
        defer { isOpening = false }
        let size = NotificationsModel.centerSize(board.records.map(NotificationsModel.guess))
        let options = WindowOptions(
            name: "center",
            level: "panel",
            width: size.width,
            height: size.height,
            anchor: WindowAnchor(mod: "status-bar", id: "notifications"),
            content: .view(AnyView(NotificationsCenterView(board: board)))
        )
        let opened = try await shell.windows.open(options)
        opened.onClosed = { [weak self] in self?.panel = nil }
        panel = opened
    }

    func end() {
        off()
        undraw()
        timers.values.forEach { $0.cancel() }
        timers.removeAll()
        try? panel?.close()
        try? toastWindow?.close()
    }

    // MARK: - Private
    private func read() {
        board.records = center.kept
        guard let panel else { return }
        let size = NotificationsModel.centerSize(board.records.map(NotificationsModel.guess))
        try? panel.resize(width: size.width, height: size.height)
    }

    // A toast with no actions goes after the web's stay; one with actions stays until it is pressed or closed.
    private func showToast(_ record: NotificationRecord) {
        board.toasts.insert(record, at: 0)
        if record.actions.isEmpty {
            timers[record.id] = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(NotificationsModel.stays))
                guard !Task.isCancelled else { return }
                self?.hideToast(record.id)
                self?.center.toastGone(record.id)
            }
        }
        place()
    }

    private func hideToast(_ id: String) {
        timers.removeValue(forKey: id)?.cancel()
        board.toasts.removeAll { $0.id == id }
        place()
    }

    // The toasts' view sized to what it holds, opened while it holds any and closed once it holds none.
    private func place() {
        guard !board.toasts.isEmpty else {
            try? toastWindow?.close()
            toastWindow = nil
            return
        }
        let size = NotificationsModel.toastsSize(board.toasts.map(NotificationsModel.guess))
        if let toastWindow {
            try? toastWindow.resize(width: size.width, height: size.height)
            return
        }
        guard !isOpeningToasts else { return }
        isOpeningToasts = true
        Task {
            defer { isOpeningToasts = false }
            let options = WindowOptions(
                name: "toasts",
                level: "panel",
                width: size.width,
                height: size.height,
                place: "top-right",
                activates: false,
                content: .view(AnyView(NotificationsToastsView(board: board)))
            )
            do {
                let opened = try await shell.windows.open(options)
                opened.onClosed = { [weak self] in self?.toastWindow = nil }
                toastWindow = opened
                place()
            } catch {
                FileHandle.standardError.write(Data("[notifications] the toasts are not shown: \(error)\n".utf8))
            }
        }
    }
}
