//
//  SeatsModel.swift
//  SeatsMod
//
//  Created by JSilver on 12/17/26.
//

import DeckitKit

// The Seats mod's decisions as plain data: its item in the status bar and the rows of its view, each from who sits as
// the shell tells it (`shell.seats`). Sizes are constants here, so nothing is asked of a view.
enum SeatsModel {
    // What the item is called, the glyph it shows and the command a press runs.
    static let name = "Seats"
    static let icon = "users"
    static let command = "show"
    // How long the item is labelled with the name of a seat that sat, and how many characters a label holds.
    static let greets: Duration = .milliseconds(4000)
    static let letters = 24
    // The view: its width, the padding round its rows, the room between two rows, and how high a row is.
    static let width = 280.0
    static let padding = 6.0
    static let gap = 2.0
    static let row = 28.0

    // The item as it stands for `seats`, or nil for none: it is there while a seat sits beside the first. Its count is
    // every seat, as many as the view's rows, and its label the name of the seat `greeted`, an id, while that seat
    // sits.
    static func item(_ seats: [ShellSeat], greeted: String? = nil) -> SeatItem? {
        guard seats.count >= 2 else { return nil }
        let came = seats.first { $0.id == greeted }
        return SeatItem(
            name: name,
            icon: icon,
            command: command,
            label: came.map { cut($0.name) } ?? "",
            count: seats.count,
            tone: "plain"
        )
    }

    // The id of the seat that sat between `before` and `now`, the last of those in `now` that were not there, or nil.
    static func came(before: [ShellSeat], now: [ShellSeat]) -> String? {
        let were = Set(before.map(\.id))
        return now.last { !were.contains($0.id) }?.id
    }

    // The rows of the view, a seat's each, in the order it is told.
    static func rows(_ seats: [ShellSeat]) -> [SeatRow] {
        seats.map { seat in
            let states = [seat.idle ? "idle" : nil, seat.following ? "following" : nil].compactMap { $0 }
            return SeatRow(
                key: "seat \(seat.id)",
                id: seat.id,
                name: seat.name,
                colour: seat.colour,
                idle: seat.idle,
                following: seat.following,
                says: states.joined(separator: ", "),
                label: ([seat.name] + states).joined(separator: ", ")
            )
        }
    }

    // How large the view is with `rows`.
    static func size(_ rows: [SeatRow]) -> SeatsSize {
        let high = Double(rows.count) * row
        return SeatsSize(width: width, height: 2 * padding + high + Double(max(0, rows.count - 1)) * gap)
    }

    // A name as a label holds it.
    static func cut(_ name: String) -> String {
        name.count > letters ? String(name.prefix(letters - 1)) + "…" : name
    }
}
