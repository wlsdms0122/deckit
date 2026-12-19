//
//  StatusBarItem.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// An item as it stands: what its mod declared and what it set, `count` nil for none.
struct StatusBarItem: Equatable {
    // MARK: - Property
    let id: String
    let name: String
    let icon: String?
    let command: String?
    let label: String
    let count: Int?
    let tone: StatusBarTone

    // MARK: - Initializer
    init(id: String, held: StatusBarHeld) {
        self.id = id
        name = held.declared.name
        icon = held.declared.icon
        command = held.declared.command
        label = held.label
        count = held.count
        tone = held.tone
    }

    init(
        id: String,
        name: String,
        icon: String? = nil,
        command: String? = nil,
        label: String = "",
        count: Int? = nil,
        tone: StatusBarTone = .plain
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.command = command
        self.label = label
        self.count = count
        self.tone = tone
    }

    // MARK: - Public
    // Whether the item shows anything: one with no glyph, no label and no count is not laid.
    var shows: Bool {
        icon != nil || !label.isEmpty || count != nil
    }

    // What the item is called: its name, what its label says, its count and whether it asks for attention.
    var title: String {
        let said = [name, label, count.map(StatusBarModel.countText) ?? "", tone == .plain ? "" : tone.rawValue]
        return said.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
