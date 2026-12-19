//
//  SwitcherPlace.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

// Where an action's row is listed, which tells how it leads: under its mod's section or in the Recent block, with the
// action glyph where it gives no icon; on the Now strip, under no section, with its mod's app icon and coloured by its
// tone; or inside a list an action opened, a value with no icon of its own.
enum SwitcherPlace: Equatable {
    case listed
    case recent
    case now
    case inside
}
