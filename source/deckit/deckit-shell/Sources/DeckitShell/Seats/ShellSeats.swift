//
//  ShellSeats.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem
import DeckitWire

// What a principal with deckit.seats knows of the seats and does to them (deckit-sdk/shell/seats). It is told plain
// data under ids of the roster's own, and what it asks is done whichever seat's press made it ask: nothing here knows
// which seat that was. A seat has its id from the moment it sits, whether or not any page read.
@MainActor
final class ShellSeats {
    // MARK: - Property
    // How many changes of the seats a page was told of the shell's own accord and has not yet taken: a page takes one
    // once its every listener heard it, and a page gone takes none.
    private(set) var untaken = 0

    private let desktop: Desktop
    private var open: Seats?
    private var channels: LayerChannels?
    private var roster = Roster()
    private var told: Roster.Told?
    private var pages: [ObjectIdentifier: any Page] = [:] // the pages told each change

    // MARK: - Initializer
    init(desktop: Desktop) {
        self.desktop = desktop
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        self.channels = channels
        try channels.answer(Channels.ShellSeats.read) { [weak self] _, _ in
            guard let self else { throw CallError("the shell has ended") }
            return Self.value(noted())
        }
        try channels.answer(Channels.ShellSeats.watch) { [weak self] _, page in
            guard let self else { throw CallError("the shell has ended") }
            let key = ObjectIdentifier(page)
            if pages[key] == nil {
                channels.whenEnds(page) { [weak self] _ in self?.pages[key] = nil }
            }
            pages[key] = page
            return .null
        }
        try channels.answer(Channels.ShellSeats.follow) { [weak self] payload, _ in
            guard let self else { throw CallError("the shell has ended") }
            let seat = payload["seat"]?.string
            let id = seat.flatMap(roster.seatOf)
            if seat != nil, id == nil { return .bool(false) }
            return .bool(desktop.follow(id))
        }
    }

    // The id the seat of the shell's id `seat` is told under, or nil for none that is told now.
    func idOf(_ seat: String) -> String? {
        roster.idOf(seat)
    }

    // Who sits is read of `open`, the seats deckit keeps open, and each change is told to every page watching.
    func serve(_ open: Seats) {
        self.open = open
        told = noted()
        desktop.onChange { [weak self] in
            guard let self else { return }
            let now = noted()
            guard now != told else { return }
            told = now
            for page in pages.values { tell(page) }
        }
    }

    // MARK: - Private
    // Who sits now, as a principal is told it.
    private func noted() -> Roster.Told {
        let seats = open.map { open in open.list() } ?? []
        return roster.told(desktop.seated.map { seat in
            let opened = seats.first { one in seat.id == Desktop.local ? one.local : one.id == seat.id }
            return Roster.Seat(
                id: seat.id,
                name: opened?.user.name ?? seat.id,
                colour: seat.colour,
                idle: opened.flatMap { opened in try? open?.isIdle(opened) } ?? false,
                following: seat.following
            )
        })
    }

    private static func value(_ told: Roster.Told) -> JSONValue {
        .object(["seats": .array(told.seats.map { seat in
            .object([
                "id": .string(seat.id),
                "name": .string(seat.name),
                "colour": .string(seat.colour),
                "idle": .bool(seat.idle),
                "following": .bool(seat.following)
            ])
        })])
    }

    private func tell(_ page: any Page) {
        guard let channels else { return }
        untaken += 1
        Task { [weak self] in
            _ = try? await channels.ask(page, on: Channels.ShellSeats.changed)
            self?.untaken -= 1
        }
    }
}
