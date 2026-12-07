//
//  MachineKeys.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// Keys held over the whole machine: the machine hands the app each wherever it is pressed.
@MainActor
public protocol MachineKeys: AnyObject {
    // Holds `keystroke`, `pressed` hearing each press. Answers what lets it go, or nil where it is held already, by
    // this app or another, or its key has no name on the machine.
    func hold(_ keystroke: Chord.Keystroke, pressed: @escaping @MainActor () -> Void) -> (@MainActor () -> Void)?
}
