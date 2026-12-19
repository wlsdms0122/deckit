//
//  AppIconSize.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// An app icon's side, as the token's `appIcon` names it.
public enum AppIconSize: Sendable {
    case small
    case row
    case lead
    case grid

    // MARK: - Property
    public var points: Double {
        switch self {
        case .small: 16
        case .row: 20
        case .lead: 32
        case .grid: 56
        }
    }
}
