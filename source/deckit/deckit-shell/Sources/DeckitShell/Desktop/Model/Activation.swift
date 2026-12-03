//
//  Activation.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// Which mods may activate for each seat, bringing their windows in front of its key window and taking its keyboard, and
// which ask for its attention. A seat's active mod may, and so may each mod the seat handed activation to since its
// last input: the mod its input reached, and each mod one that may asks of. What a mod does by activation it does for
// one seat, its cause: of the seats it may activate for, the one whose input reached it last, the inputs counted in
// the order they arrive here. A mod held back from activating asks for the seat's attention until it is the seat's
// active mod or has no window open. And the order the mods were the seat's active mod in, the latest first. Mods are
// named by their ids, seats by the tokens the caller keeps.
public struct Activation<Seat: Hashable, Mod: Hashable> {
    private struct Held {
        // Its active mod, or nil.
        var active: Mod?
        var handed: Set<Mod> = []
        // The order of the seat's last input that reached each mod, itself or handed on.
        var reached: [Mod: Int] = [:]
        // The mods that ask for its attention, in the order they first asked.
        var attention: [Mod] = []
        // Each mod that was its active mod, the latest first.
        var fronts: [Mod] = []

        func orderOf(_ mod: Mod) -> Int {
            reached[mod] ?? 0
        }
    }

    // MARK: - Property
    // The seats, in the order they sat.
    private var seatOrder: [Seat] = []
    private var seats: [Seat: Held] = [:]
    // How many inputs arrived: the order of the last one.
    private var arrived = 0

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    public mutating func addSeat(_ seat: Seat) {
        guard seats[seat] == nil else { return }
        seatOrder.append(seat)
        seats[seat] = Held()
    }

    public mutating func removeSeat(_ seat: Seat) {
        guard seats.removeValue(forKey: seat) != nil else { return }
        seatOrder.removeAll { $0 == seat }
    }

    // The mod of the window that has the seat's keyboard, or nil: it asks for that seat's attention no more, and comes
    // first of those that were the seat's active mod.
    public mutating func setActive(_ seat: Seat, _ mod: Mod?) {
        guard var held = seats[seat] else { return }
        held.active = mod
        if let mod {
            held.attention.removeAll { $0 == mod }
            if held.fronts.first != mod { held.fronts = [mod] + held.fronts.filter { $0 != mod } }
        }
        seats[seat] = held
    }

    // The seat's input reached `mod`, or no mod (nil): what it handed before is over, and that mod alone is handed it.
    public mutating func input(_ seat: Seat, _ mod: Mod?) {
        guard var held = seats[seat] else { return }
        held.handed = mod.map { [$0] } ?? []
        arrived += 1
        if let mod { held.reached[mod] = arrived }
        seats[seat] = held
    }

    // `from` asks `to`: `to` may activate for each seat `from` may activate for, reached by the input of that seat that
    // reached `from`.
    public mutating func request(from: Mod, to: Mod) {
        for seat in seatOrder where mayActivate(seat, from) {
            var held = seats[seat]!
            held.handed.insert(to)
            held.reached[to] = max(held.orderOf(to), held.orderOf(from))
            seats[seat] = held
        }
    }

    // The seat `mod` acts for as it activates: of the seats it may activate for, the one whose input reached it last,
    // the one that sat first of those none reached it; or nil where it may activate for none.
    public func causeOf(_ mod: Mod) -> Seat? {
        var cause: Seat?
        for seat in seatOrder where mayActivate(seat, mod) {
            if let current = cause, seats[seat]!.orderOf(mod) <= seats[current]!.orderOf(mod) { continue }
            cause = seat
        }
        return cause
    }

    // The seat's active mod, or nil.
    public func activeOf(_ seat: Seat) -> Mod? {
        seats[seat]?.active
    }

    // The mods that were the seat's active mod, each once, the one that was last first.
    public func frontsOf(_ seat: Seat) -> [Mod] {
        seats[seat]?.fronts ?? []
    }

    public func mayActivate(_ seat: Seat, _ mod: Mod?) -> Bool {
        guard let held = seats[seat], let mod else { return false }
        return held.active == mod || held.handed.contains(mod)
    }

    // `mod` was held back from activating for the seat.
    public mutating func requestAttention(_ seat: Seat, _ mod: Mod) {
        guard var held = seats[seat], !held.attention.contains(mod) else { return }
        held.attention.append(mod)
        seats[seat] = held
    }

    // `mod` has no window open: it asks no seat's attention.
    public mutating func cancelAttention(_ mod: Mod) {
        for seat in seatOrder { seats[seat]!.attention.removeAll { $0 == mod } }
    }

    // The mods that ask for the seat's attention, in the order they first asked.
    public func attentionOf(_ seat: Seat) -> [Mod] {
        seats[seat]?.attention ?? []
    }
}
