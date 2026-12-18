//
//  SwitcherUses.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The uses of listed actions, kept in the records under `use` by what each runs: a mod gives an action the same
// value each time, and a declared one names the same command and args. The most used are kept.
enum SwitcherUses {
    // The record they are kept in.
    static let record = "use"
    // The most uses kept.
    static let keptLimit = 60

    // What `action` is kept by.
    static func key(of action: SwitcherAction) -> String {
        let run: Value = action.command.isEmpty
            ? action.value
            : .object(["command": .string(action.command), "args": action.args])
        return written(.array([.string(action.mod), run]))
    }

    // The uses kept in `value`, by key.
    static func read(_ value: Value?) -> [String: SwitcherUse] {
        guard case let .object(members)? = value else { return [:] }
        return members.compactMapValues(SwitcherUse.init)
    }

    // The weight of each use at `now`, by key.
    static func weights(_ uses: [String: SwitcherUse], now: Double) -> [String: Double] {
        uses.mapValues { $0.frecency(now: now) }
    }

    // `uses` with one more of `action` at `now`, the most used kept, as the records keep them.
    static func adding(_ action: SwitcherAction, to uses: [String: SwitcherUse], now: Double) -> Value {
        var added = uses
        let key = key(of: action)
        added[key] = SwitcherUse(count: (uses[key]?.count ?? 0) + 1, at: now)
        let kept = added.sorted { $0.value.frecency(now: now) > $1.value.frecency(now: now) }.prefix(keptLimit)
        return .object(Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value.value) }))
    }

    // `value` written out the same each time: the members of an object in the order of their names.
    private static func written(_ value: Value) -> String {
        switch value {
        case .null, .function:
            "null"

        case let .bool(bool):
            "\(bool)"

        case let .number(number):
            "\(number)"

        case let .string(string):
            "\"\(string)\""

        case let .array(values):
            "[\(values.map(written).joined(separator: ","))]"

        case let .object(members):
            "{\(written(members: members))}"
        }
    }

    private static func written(members: [String: Value]) -> String {
        members.sorted { $0.key < $1.key }
            .map { "\(written(.string($0.key))):\(written($0.value))" }
            .joined(separator: ",")
    }
}
