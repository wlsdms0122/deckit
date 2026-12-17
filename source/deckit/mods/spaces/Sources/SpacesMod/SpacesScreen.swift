//
//  SpacesScreen.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import SwiftUI
import DeckitKit

// The map under the item: it reads the spaces, the seats and the apps as they change, tells the item, and does what
// its cells ask of the shell.
@MainActor
final class SpacesScreen {
    // MARK: - Property
    private let shell: ShellHandle
    private let onItem: (SpacesItem?) -> Void
    private let board = SpacesBoard()
    private var spaces: [ShellSpace] = []
    private var reads = 0
    private var window: WindowHandle?
    private var isOpening = false
    private var isEnded = false

    // MARK: - Initializer
    init(shell: ShellHandle, onItem: @escaping (SpacesItem?) -> Void) {
        self.shell = shell
        self.onItem = onItem
        board.onGo = { [weak self] space in self?.go(space) }
        board.onAdd = { [weak self] in self?.add() }
        board.onRename = { [weak self] space, name in self?.act { try await $0.rename(space, name) } }
        board.onMove = { [weak self] window, space in self?.act { try await $0.moveWindow(window, space) } }
        board.onMenu = { [weak self] cell in self?.menu(cell) ?? [] }
    }

    // MARK: - Public
    func start() async throws {
        try await shell.spaces.onChange { [weak self] in self?.read() }
        try await shell.seats.watch { [weak self] in self?.read() }
        read()
    }

    // The map opened, or put away where it stands.
    func toggle() async throws {
        if let window { return try window.toggle() }
        guard !isOpening else { return }
        isOpening = true
        defer { isOpening = false }
        let size = Self.size(board.cells.count)
        let options = WindowOptions(
            name: "spaces",
            level: "panel",
            width: size.width,
            height: size.height,
            anchor: WindowAnchor(mod: "status-bar", id: "spaces"),
            content: .view(AnyView(SpacesView(board: board)))
        )
        let opened = try await shell.windows.open(options)
        opened.onClosed = { [weak self] in self?.window = nil }
        window = opened
    }

    func end() {
        isEnded = true
    }

    // MARK: - Private
    private func read() {
        reads += 1
        let turn = reads
        Task {
            do {
                let spaces = try await shell.spaces.list()
                let seats = try await shell.seats.list()
                let desktop = try await shell.spaces.size()
                let apps = try await shell.mods.list()
                guard turn == reads, !isEnded else { return }
                self.spaces = spaces
                board.icons = Dictionary(apps.map { ($0.id, $0.icon) }) { first, _ in first }
                draw(SpacesModel.cells(spaces, seats, desktop), SpacesModel.item(spaces, seats))
            } catch {
                Self.log("the spaces are not read", error)
            }
        }
    }

    private func draw(_ cells: [SpacesCell], _ item: SpacesItem) {
        onItem(item)
        board.cells = cells
        guard let window else { return }
        let size = Self.size(cells.count)
        do {
            try window.resize(width: size.width, height: size.height)
        } catch {
            Self.log("the map is not resized", error)
        }
    }

    // A press on a miniature goes there and puts the map away.
    private func go(_ space: String) {
        act { try await $0.go(space) }
        try? window?.close()
    }

    private func add() {
        let name = SpacesModel.newName(spaces)
        act { try await $0.add(name) }
    }

    private func menu(_ cell: SpacesCell) -> [MenuItem] {
        guard let id = cell.space, let space = spaces.first(where: { $0.id == id }) else { return [] }
        var items = [MenuItem("Rename") { [weak self] in self?.board.editing = cell.id }]
        for (label, step) in [("Move Left", -1), ("Move Right", 1)] {
            guard let order = SpacesModel.moved(spaces, id, step) else { continue }
            items.append(MenuItem(label) { [weak self] in self?.act { try await $0.reorder(order) } })
        }
        for colour in SpacesModel.colours {
            let value = SpacesModel.background(colour)
            guard space.background != value else { continue }
            items.append(MenuItem("Background \(colour.capitalized)") { [weak self] in
                self?.act { try await $0.setBackground(id, value) }
            })
        }
        if space.background != nil {
            items.append(MenuItem("No Background") { [weak self] in self?.act { try await $0.setBackground(id, nil) } })
        }
        if spaces.count > 1 {
            items.append(MenuItem("Remove") { [weak self] in self?.act { try await $0.remove(id) } })
        }
        return items
    }

    // The shell asked; what it answers comes back through the change it tells.
    private func act(_ call: @escaping (ShellSpaces) async throws -> [ShellSpace]) {
        let spaces = shell.spaces
        Task {
            do {
                _ = try await call(spaces)
            } catch {
                Self.log("not done", error)
            }
        }
    }

    // The map is one cell to a row, as the listbox lays it.
    private static func size(_ count: Int) -> CGSize {
        SpacesModel.size(max(count, 1), columns: 1)
    }

    private static func log(_ what: String, _ error: Error) {
        FileHandle.standardError.write(Data("[spaces] \(what): \(error)\n".utf8))
    }
}
