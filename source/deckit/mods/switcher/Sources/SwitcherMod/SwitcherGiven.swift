//
//  SwitcherGiven.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The actions each connected mod set through `switcher/actions`, kept until it disconnects: a list, or an object
// whose `list()` answers those listed under it, `now()` those on top until something is typed, `search(query,
// within)` those for what is typed, `within` null or the value of the action whose list is open, and whose
// `run(value)` runs the value of one picked.
@MainActor
final class SwitcherGiven {
    // MARK: - Property
    // The most Now actions, taken a round at a time across mods.
    static let nowLimit = 3

    private var given: [String: Value] = [:]

    // MARK: - Public
    func exports(for connection: Exports.Connection) -> Value {
        let mod = connection.credential.mod
        return .object([
            "setActions": .function(Function { [weak self] args in
                await self?.set(args.first ?? .null, of: mod)
                return .null
            })
        ])
    }

    // Keeps `actions` as what `mod` set, in place of what it set before.
    func set(_ actions: Value, of mod: String) {
        given[mod] = actions
    }

    func leave(_ mod: String) {
        given[mod] = nil
    }

    func actions() async -> [SwitcherAction] {
        var actions: [SwitcherAction] = []
        for mod in given.keys.sorted() {
            guard let source = given[mod] else { continue }
            var listed = source
            if case let .function(list)? = source.member("list") {
                listed = (try? await list.call([])) ?? .null
            }
            actions += Self.read(listed, of: mod)
        }
        return actions
    }

    // The Now actions: each mod's first, then each one's second, and so on, `nowLimit` at most.
    func now() async -> [SwitcherAction] {
        var buckets: [[SwitcherAction]] = []
        for mod in given.keys.sorted() {
            guard case let .function(now)? = given[mod]?.member("now") else { continue }
            buckets.append(Self.read((try? await now.call([])) ?? .null, of: mod))
        }
        var actions: [SwitcherAction] = []
        for depth in 0..<(buckets.map(\.count).max() ?? 0) {
            actions += buckets.filter { $0.count > depth }.map { $0[depth] }
        }
        return Array(actions.prefix(Self.nowLimit))
    }

    // What mods answer for `query`, or, `within` an action whose list is open, what its mod answers there.
    func searched(_ query: String, within: SwitcherAction? = nil) async -> [SwitcherAction] {
        var actions: [SwitcherAction] = []
        for mod in given.keys.sorted() where within == nil || within?.mod == mod {
            guard case let .function(search)? = given[mod]?.member("search"),
                let answered = try? await search.call([.string(query), within?.value ?? .null])
            else { continue }
            actions += Self.read(answered, of: mod)
        }
        return actions
    }

    // What the run left for the person, a string, or anything else where it left nothing to say.
    func run(_ action: SwitcherAction) async throws -> Value {
        guard case let .function(run)? = given[action.mod]?.member("run") else {
            throw DeckitError("\(action.mod) runs no action now")
        }
        return try await run.call([action.value])
    }

    // MARK: - Private
    private static func read(_ actions: Value, of mod: String) -> [SwitcherAction] {
        guard case let .array(each) = actions else { return [] }
        return each.compactMap { SwitcherAction.given($0, of: mod) }
    }
}
