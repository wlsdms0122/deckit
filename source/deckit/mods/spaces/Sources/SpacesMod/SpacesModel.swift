//
//  SpacesModel.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import DeckitKit

// The map of spaces as data: which space is here, the item that names it, the cells, the map's size and the steps
// of its keys, from the spaces, the seats and the desktop's size.
enum SpacesModel {
    static let command = "toggle"
    static let name = "Spaces"
    static let icon = "columns"
    static let letters = 24
    static let miniature = CGSize(width: 144, height: 90)
    static let nameHeight: Double = 24
    static let columns = 3
    static let gap: Double = 8
    static let padding: Double = 8
    static let least: Double = 12
    static let colours = ["blue", "green", "orange", "purple", "pink", "teal"]
    static let add = "add"

    // The seat the map shows: the one followed, else the first.
    static func shown(_ seats: [ShellSeat]) -> ShellSeat? {
        seats.first { $0.following } ?? seats.first
    }

    // The space the shown seat is in, else the first.
    static func here(_ spaces: [ShellSpace], _ seats: [ShellSeat]) -> String? {
        let seat = shown(seats)
        return spaces.first { space in seat.map { space.seats.contains($0.id) } ?? false }?.id ?? spaces.first?.id
    }

    static func item(_ spaces: [ShellSpace], _ seats: [ShellSeat]) -> SpacesItem {
        let here = here(spaces, seats)
        let name = spaces.first { $0.id == here }?.name ?? ""
        return SpacesItem(label: cut(name, letters), tone: "plain")
    }

    static func cut(_ text: String, _ most: Int) -> String {
        text.count > most ? String(text.prefix(most - 1)) + "…" : text
    }

    // Each window of the space, scaled by the one factor the desktop fits the miniature by, centred.
    static func outlines(_ space: ShellSpace, _ desktop: CGSize) -> [SpacesOutline] {
        let scale = min(miniature.width / desktop.width, miniature.height / desktop.height)
        let left = (miniature.width - desktop.width * scale) / 2
        let top = (miniature.height - desktop.height * scale) / 2
        return space.windows.map { window in
            SpacesOutline(
                id: window.id,
                mod: window.mod,
                frame: CGRect(
                    x: rounded(left + window.frame.minX * scale),
                    y: rounded(top + window.frame.minY * scale),
                    width: max(least, rounded(window.frame.width * scale)),
                    height: max(least, rounded(window.frame.height * scale))
                )
            )
        }
    }

    static func cells(_ spaces: [ShellSpace], _ seats: [ShellSeat], _ desktop: CGSize) -> [SpacesCell] {
        let here = here(spaces, seats)
        let colours = Dictionary(seats.map { ($0.id, $0.colour) }) { first, _ in first }
        let cells = spaces.map { space in
            SpacesCell(
                id: "space \(space.id)",
                space: space.id,
                name: space.name,
                background: space.background,
                isHere: space.id == here,
                seats: space.seats.compactMap { colours[$0] },
                outlines: outlines(space, desktop)
            )
        }
        return cells + [.add]
    }

    // The map's size for `count` cells laid `columns` to a row.
    static func size(_ count: Int, columns: Int = columns) -> CGSize {
        let across = Double(min(columns, count))
        let rows = Double((count + columns - 1) / columns)
        return CGSize(
            width: 2 * padding + across * miniature.width + (across - 1) * gap,
            height: 2 * padding + rows * (miniature.height + nameHeight) + (rows - 1) * gap
        )
    }

    // A new space's name: "Space n", n the first from one past the count that no space is named.
    static func newName(_ spaces: [ShellSpace]) -> String {
        let names = Set(spaces.map(\.name))
        var number = spaces.count + 1
        while names.contains("Space \(number)") { number += 1 }
        return "Space \(number)"
    }

    // The order with the space swapped `step` places along, or nil past an end.
    static func moved(_ spaces: [ShellSpace], _ id: String, _ step: Int) -> [String]? {
        var ids = spaces.map(\.id)
        guard let at = ids.firstIndex(of: id), ids.indices.contains(at + step) else { return nil }
        ids.swapAt(at, at + step)
        return ids
    }

    // The colour a background named `name` stands for.
    static func background(_ name: String) -> String {
        "color-mix(in srgb, var(--deckit-seat-\(name)) 32%, var(--deckit-background))"
    }

    private static func rounded(_ value: Double) -> Double {
        (value + 0.5).rounded(.down)
    }
}
