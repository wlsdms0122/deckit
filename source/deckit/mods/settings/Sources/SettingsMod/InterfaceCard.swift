//
//  InterfaceCard.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import DeckitKit

// An interface's card in the Interfaces section, as the web's: the mods that provide it in their queue, the earliest
// first, its owner chipped, and the menu that pins a provider or clears the pin. A provider kept in the queue and not
// found has no name and goes by its id; one kept with a problem is offered only while it holds the pin.
struct InterfaceCard: Equatable, Identifiable {
    // MARK: - Property
    // The menu's value that clears the pin, which no mod's id is.
    static let automatic = ""

    // The interface.
    let id: String
    let description: String
    let choices: [PartChoice<String>]
    // The value of `choices` chosen.
    let chosen: String
    let rows: [HandlerRow]

    // MARK: - Public
    // A card for each queue of `listed`, as `deckit.mods.interfaces()` answers them.
    static func cards(_ listed: Value?) -> [InterfaceCard] {
        guard case let .array(queues)? = listed else { return [] }
        return queues.compactMap(card)
    }

    // MARK: - Private
    private static func card(_ queue: Value) -> InterfaceCard? {
        guard let id = queue.member("interface")?.string else { return nil }
        let providers: [Value] = if case let .array(providers)? = queue.member("providers") { providers } else { [] }
        let owner = queue.member("owner")?.string
        let isPinned = queue.member("pinned") == .bool(true)
        let offered = providers.filter { provider in
            provider.member("pinnable") == .bool(true) || (isPinned && identifier(provider) == owner)
        }
        let automaticLabel = providers.first.map { first in "Automatic: \(name(first))" } ?? "Automatic"
        let choices = [PartChoice(automatic, label: automaticLabel)]
            + offered.map { provider in PartChoice(identifier(provider), label: "Pinned: \(name(provider))") }
        let definer = queue.member("name")?.string
        return InterfaceCard(
            id: id,
            description: definer.map { definer in "Defined by \(definer)." } ?? "No mod found defines it.",
            choices: choices,
            chosen: isPinned ? owner ?? automatic : automatic,
            rows: providers.enumerated().map { index, provider in row(provider, at: index, owner: owner) }
        )
    }

    private static func row(_ provider: Value, at index: Int, owner: String?) -> HandlerRow {
        let id = identifier(provider)
        let found = provider.member("name")?.string
        let owns = id == owner
        let majors: [Value] = if case let .array(majors)? = provider.member("majors") { majors } else { [] }
        let help = if let found {
            owns
                ? "\(found) owns it: the mods that use it reach \(found)"
                : "\(found) provides it and waits in line: no one reaches it by this name"
        } else {
            "\(id) is not found and keeps its place in line" + (owns ? ": the mods that use it reach no one by it" : "")
        }
        return HandlerRow(
            id: id,
            position: String(index + 1),
            label: name(provider),
            trailing: majors.compactMap(\.number).map { major in "v\(Int(major))" }.joined(separator: ", "),
            isMuted: !owns || found == nil,
            isOwner: owns,
            help: help
        )
    }

    private static func identifier(_ provider: Value) -> String {
        provider.member("id")?.string ?? ""
    }

    private static func name(_ provider: Value) -> String {
        provider.member("name")?.string ?? "\(identifier(provider)) (not found)"
    }
}
