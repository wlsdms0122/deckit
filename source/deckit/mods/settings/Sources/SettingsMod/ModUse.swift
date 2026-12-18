//
//  ModUse.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// An interface a mod uses, at the major it uses, as the web's chip says it: with its owner's name where another mod
// owns it. Using one is never required, so one that reaches no one is drawn quiet, with its problem said over it.
struct ModUse: Equatable, Identifiable {
    // MARK: - Property
    let interface: String
    let major: Int
    // The name of its owner among its providers; empty where the mod itself owns it or none does.
    let name: String
    // Whether a mod other than the one using it owns it.
    let isOwned: Bool
    let problem: String

    var id: String { "\(interface) v\(major)" }
    // The chip's words.
    var text: String { name.isEmpty ? id : "\(id) · \(name)" }
    // Whether it reaches no one or has a problem.
    var isQuiet: Bool { !isOwned || !problem.isEmpty }
    // What is said over a quiet one.
    var why: String {
        if !problem.isEmpty { return problem }
        return isOwned ? "" : "No other mod owns \(interface)"
    }

    // MARK: - Public
    // Each interface the mod `id` uses, read from the queues `deckit.mods.interfaces()` answers.
    static func uses(of id: String, in interfaces: Value?) -> [ModUse] {
        guard case let .array(queues)? = interfaces else { return [] }
        return queues.flatMap { queue in
            clients(of: queue).filter { client in client.member("id")?.string == id }.map { client in
                use(by: id, of: queue, client: client)
            }
        }
    }

    // MARK: - Private
    private static func clients(of queue: Value) -> [Value] {
        guard case let .array(clients)? = queue.member("clients") else { return [] }
        return clients
    }

    private static func use(by id: String, of queue: Value, client: Value) -> ModUse {
        let owner = queue.member("owner")?.string.flatMap { owner in owner == id ? nil : owner }
        var name = ""
        if let owner, case let .array(providers)? = queue.member("providers") {
            name = providers.first { provider in provider.member("id")?.string == owner }?.member("name")?.string ?? ""
        }
        return ModUse(
            interface: queue.member("interface")?.string ?? "",
            major: Int(client.member("major")?.number ?? 0),
            name: name,
            isOwned: owner != nil,
            problem: client.member("problem")?.string ?? ""
        )
    }
}
