//
//  ButtonSize.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// A text button's height, as `ui.button`'s `size` names it.
public enum ButtonSize: Sendable {
    case small
    case medium

    // MARK: - Property
    var height: Double {
        switch self {
        case .small: 24
        case .medium: 28
        }
    }
}
