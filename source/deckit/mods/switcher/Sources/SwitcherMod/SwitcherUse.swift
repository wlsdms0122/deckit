//
//  SwitcherUse.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// How often a listed action ran and when it last did, in seconds since 1970, kept to rank the Recent block.
struct SwitcherUse: Equatable {
    // MARK: - Property
    let count: Double
    let at: Double

    // As kept in the records.
    var value: Value {
        .object(["count": .number(count), "at": .number(at)])
    }

    // MARK: - Initializer
    init(count: Double, at: Double) {
        self.count = count
        self.at = at
    }

    // One kept in the records, none where it is not one.
    init?(_ value: Value) {
        guard let count = value.member("count")?.number, let at = value.member("at")?.number else { return nil }
        self.init(count: count, at: at)
    }

    // MARK: - Public
    // Its weight at `now`: the uses, more the later; the time, too small to outweigh a use, only breaks ties.
    func frecency(now: Double) -> Double {
        let hours = (now - at) / 3600
        let weight = hours < 1 ? 4 : hours < 24 ? 2 : hours < 168 ? 1 : hours < 720 ? 0.5 : 0.2
        return min(count, 30) * weight + at / 1e12
    }
}
