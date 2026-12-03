//
//  Roster.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What a mod is told of the seats, as plain data. Each seat is told under an id made here, a count as text, which says
// nothing of the seat or the user it names: no id tells the machine's seat from another, and one that left and sits
// again is told under a new one.
public struct Roster: Sendable {
    // A seat as the shell has it, or as a mod is told it: `id` the shell's, or the one it is told under.
    public struct Seat: Equatable, Sendable, Encodable {
        // MARK: - Property
        public var id: String
        public var name: String
        public var colour: String
        public var idle: Bool
        public var following: Bool

        // MARK: - Initializer
        public init(id: String, name: String, colour: String, idle: Bool = false, following: Bool = false) {
            self.id = id
            self.name = name
            self.colour = colour
            self.idle = idle
            self.following = following
        }
    }

    // The seats as a mod is told them.
    public struct Told: Equatable, Sendable, Encodable {
        public var seats: [Seat]
    }

    // MARK: - Property
    // A seat's id in the shell -> the id it is told under.
    private var ids: [String: String] = [:]
    // How many ids were made.
    private var made = 0

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    // `seats` as a mod is told them, of the shell's seats now, in the order they sat. A seat no longer in them loses
    // its id. An id is made as its seat is first in them, so the caller hands every change here for the ids to follow
    // what happened and not who read.
    public mutating func told(_ seats: [Seat]) -> Told {
        let standing = Set(seats.map(\.id))
        ids = ids.filter { standing.contains($0.key) }
        for seat in seats where ids[seat.id] == nil {
            made += 1
            ids[seat.id] = String(made)
        }
        return Told(seats: seats.map { seat in
            var told = seat
            told.id = ids[seat.id] ?? ""
            return told
        })
    }

    // The id the seat of the shell's id `seat` is told under, or nil for none that is told now.
    public func idOf(_ seat: String) -> String? {
        ids[seat]
    }

    // The shell's id of the seat told under `id`, or nil for none that is told now.
    public func seatOf(_ id: String) -> String? {
        ids.first { $0.value == id }?.key
    }
}
