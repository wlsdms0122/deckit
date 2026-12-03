//
//  MachineReveal.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A file shown among its folder's in the machine's file browser.
@MainActor
public protocol MachineReveal: AnyObject {
    // `path` is absolute and names a file there.
    func reveal(_ path: String)
}
