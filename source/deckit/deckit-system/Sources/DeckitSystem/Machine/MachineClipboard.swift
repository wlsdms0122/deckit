//
//  MachineClipboard.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// What is copied on the machine, as text.
@MainActor
public protocol MachineClipboard: AnyObject {
    func readText() -> String
    func writeText(_ text: String)
}
