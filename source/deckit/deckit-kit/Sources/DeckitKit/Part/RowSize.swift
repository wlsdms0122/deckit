//
//  RowSize.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// The size of a row of a list: its least height and the room between its glyph and its words, in points.
public enum RowSize: Sendable {
    case medium
    case small

    // MARK: - Property
    public var height: Double {
        switch self {
        case .medium: 28
        case .small: 24
        }
    }

    public var gap: Double {
        switch self {
        case .medium: 8
        case .small: 6
        }
    }
}
