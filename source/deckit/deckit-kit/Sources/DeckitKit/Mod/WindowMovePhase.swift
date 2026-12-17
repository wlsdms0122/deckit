//
//  WindowMovePhase.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// Where a drag that moves a window stands.
public enum WindowMovePhase: String, Sendable {
    case began
    case changed
    case ended
}
