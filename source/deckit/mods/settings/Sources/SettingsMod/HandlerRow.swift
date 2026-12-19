//
//  HandlerRow.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import Foundation

// A line of a list of mods in turn, as the web's handler list: its position, its name, what it trails with, and what
// is said over it; a muted one is drawn quiet.
struct HandlerRow: Equatable, Identifiable {
    // MARK: - Property
    // What a row shows where it has no position.
    static let noPosition = "–"

    let id: String
    let position: String
    let label: String
    let trailing: String
    let isMuted: Bool
    // Whether it is the owner of an interface, shown by a chip.
    let isOwner: Bool
    let help: String

    // MARK: - Initializer
    init(
        id: String,
        position: String,
        label: String,
        trailing: String = "",
        isMuted: Bool = false,
        isOwner: Bool = false,
        help: String = ""
    ) {
        self.id = id
        self.position = position
        self.label = label
        self.trailing = trailing
        self.isMuted = isMuted
        self.isOwner = isOwner
        self.help = help
    }
}
