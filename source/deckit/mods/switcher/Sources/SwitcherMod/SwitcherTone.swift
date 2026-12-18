//
//  SwitcherTone.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

// The state an action says by name, one scale for every readout: `info` where it names none or another.
enum SwitcherTone: String, Equatable {
    case info
    case ok
    case warn
    case alert
}
