//
//  QuickPickKind.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// What a quick pick's row is, as `optionOf` tells the web quick pick: an option, one that cannot be picked, or a
// heading, no option at all.
public enum QuickPickKind: Equatable, Sendable {
    case option
    case disabled
    case heading
}
