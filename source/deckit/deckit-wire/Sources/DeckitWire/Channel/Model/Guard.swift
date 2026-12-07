//
//  Guard.swift
//  DeckitWire
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// Who may send on a channel that goes to main.
public enum Guard: Hashable, Sendable {
    // Any page, what it may ask judged by what answers it.
    case anyPage
    // A mod's page.
    case modPage
    // A mod's page granted the permission of this id.
    case permission(String)
    // A mod's page granted the permission the picker picks from the payload, or any mod's page where it picks none.
    case picker(Picker)
}
