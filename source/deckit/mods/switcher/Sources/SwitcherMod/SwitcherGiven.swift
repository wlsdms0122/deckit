//
//  SwitcherGiven.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The actions each connected mod set through `switcher/actions`, kept until it disconnects: a list, or an object
// whose `now()` answers one, whose `search(query, null)` answers those for what is typed, and whose `run(value)`
// runs the value of one picked.
@MainActor
final class SwitcherGiven {
    // MARK: - Property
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

    func leave(_ mod: String) {
        given[mod] = nil
    }

    func actions() async -> [SwitcherAction] {
        var actions: [SwitcherAction] = []
        for mod in given.keys.sorted() {
            guard let source = given[mod] else { continue }
            var listed = source
            if case let .function(now)? = source.member("now") {
                listed = (try? await now.call([])) ?? .null
            }
            guard case let .array(each) = listed else { continue }
            actions += each.compactMap { SwitcherAction.given($0, of: mod) }
        }
        return actions
    }

    func searched(_ query: String) async -> [SwitcherAction] {
        var actions: [SwitcherAction] = []
        for mod in given.keys.sorted() {
            guard case let .function(search)? = given[mod]?.member("search"),
                case let .array(each)? = try? await search.call([.string(query), .null])
            else { continue }
            actions += each.compactMap { SwitcherAction.given($0, of: mod) }
        }
        return actions
    }

    func run(_ action: SwitcherAction) async throws {
        guard case let .function(run)? = given[action.mod]?.member("run") else {
            throw DeckitError("\(action.mod) runs no action now")
        }
        _ = try await run.call([action.value])
    }

    // MARK: - Private
    private func set(_ actions: Value, of mod: String) {
        given[mod] = actions
    }
}
