//
//  Colours.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// Which colour each seat is told apart by, of `names`, the colours in the order they are taken. A seat takes the first
// colour the fewest seats have, a free one while there is any, and gives it back as it leaves. Seats are named by the
// tokens the caller keeps.
public struct Colours<Seat: Hashable> {
    // MARK: - Property
    public let names: [String]
    // Each seat's colour's name.
    private var taken: [Seat: String] = [:]

    // MARK: - Initializer
    public init(_ names: [String]) {
        self.names = names
    }

    // MARK: - Public
    @discardableResult
    public mutating func take(_ seat: Seat) -> String {
        if let name = taken[seat] { return name }
        let held = Array(taken.values)
        let count = { (name: String) in held.filter { $0 == name }.count }
        let least = names.map(count).min() ?? 0
        let name = names.first { count($0) == least } ?? ""
        taken[seat] = name
        return name
    }

    public mutating func give(_ seat: Seat) {
        taken[seat] = nil
    }

    // The name of the colour `seat` has, or nil.
    public func of(_ seat: Seat) -> String? {
        taken[seat]
    }
}
