//
//  SeatsScreen.swift
//  SeatsMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import SwiftUI
import DeckitKit

// What the Seats mod shows while a screen stands: it reads who sits from `shell.seats` at the start and at each
// change, hands `onItem` the item as it is to stand, or nil for none, and keeps the view's rows. `toggle()` shows the
// view under the mod's item in the status bar, or puts it away; `end()` stops it.
@MainActor
final class SeatsScreen {
    // MARK: - Property
    private let shell: ShellHandle
    private let onItem: (SeatItem?) -> Void
    private let board = SeatsBoard()
    // Who sits, as last read, whether they were read once, and how many times they were asked.
    private var seats: [ShellSeat] = []
    private var isKnown = false
    private var reads = 0
    // The id of the seat the item is labelled with now, and the wait that ends that.
    private var greeted: String?
    private var greeting: Task<Void, Never>?
    // The view's window, once it opened.
    private var window: WindowHandle?
    private var isOpening = false
    private var isEnded = false

    // MARK: - Initializer
    init(shell: ShellHandle, onItem: @escaping (SeatItem?) -> Void) {
        self.shell = shell
        self.onItem = onItem
        board.onPress = { [weak self] row in self?.press(row) }
    }

    // MARK: - Public
    func start() async throws {
        try await shell.seats.watch { [weak self] in self?.read() }
        read()
    }

    func toggle() async throws {
        if let window { return try window.toggle() }
        guard !isOpening else { return }
        isOpening = true
        defer { isOpening = false }
        let size = SeatsModel.size(SeatsModel.rows(seats))
        let options = WindowOptions(
            name: "seats",
            level: "panel",
            width: size.width,
            height: size.height,
            anchor: WindowAnchor(mod: "status-bar", id: "seats"),
            content: .view(AnyView(SeatsView(board: board)))
        )
        let opened = try await shell.windows.open(options)
        window = opened
        let rows = SeatsModel.rows(seats)
        let now = SeatsModel.size(rows)
        if !rows.isEmpty && now != size { try opened.resize(width: now.width, height: now.height) }
    }

    func end() {
        isEnded = true
        greeting?.cancel()
    }

    // MARK: - Private
    // Who sits, read anew: an answer a later read overtook is dropped. A seat that sat since the last read labels the
    // item for a while.
    private func read() {
        reads += 1
        let turn = reads
        Task {
            do {
                let now = try await shell.seats.list()
                guard turn == reads, !isEnded else { return }
                let came = isKnown ? SeatsModel.came(before: seats, now: now) : nil
                seats = now
                isKnown = true
                if let came { greet(came) }
                draw()
            } catch {
                Self.log("the seats are not read", error)
            }
        }
    }

    private func greet(_ seat: String) {
        greeted = seat
        greeting?.cancel()
        greeting = Task { [weak self] in
            try? await Task.sleep(for: SeatsModel.greets)
            guard !Task.isCancelled, let self else { return }
            greeted = nil
            draw()
        }
    }

    private func draw() {
        onItem(SeatsModel.item(seats, greeted: greeted))
        let rows = SeatsModel.rows(seats)
        board.rows = rows
        let size = SeatsModel.size(rows)
        guard !rows.isEmpty, let window else { return }
        do {
            try window.resize(width: size.width, height: size.height)
        } catch {
            Self.log("the view is not resized", error)
        }
    }

    private func press(_ row: SeatRow) {
        let seats = shell.seats
        Task {
            do {
                _ = try await seats.follow(row.following ? nil : row.id)
            } catch {
                Self.log("not done", error)
            }
        }
    }

    private static func log(_ what: String, _ error: Error) {
        FileHandle.standardError.write(Data("[seats] \(what): \(error)\n".utf8))
    }
}
