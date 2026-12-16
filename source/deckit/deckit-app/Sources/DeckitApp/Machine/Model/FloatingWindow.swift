//
//  FloatingWindow.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import DeckitShell

// A window floating over every app's and the stage it holds.
@MainActor
struct FloatingWindow {
    // MARK: - Property
    let window: HostWindow
    let stage: Stage
}
