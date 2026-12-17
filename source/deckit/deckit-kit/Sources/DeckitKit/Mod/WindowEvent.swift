//
//  WindowEvent.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// A change of a window's state the app told: shown, no longer key, its room in the bar changed, or closed.
public enum WindowEvent: Equatable, Sendable {
    case didAppear
    case didResignKey
    case didChangeRoom
    case didClose
}
