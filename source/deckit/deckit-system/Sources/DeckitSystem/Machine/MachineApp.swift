//
//  MachineApp.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// The app deckit runs in: what it is and what runs it, outermost first, and its restart.
@MainActor
public protocol MachineApp: AnyObject {
    var app: (name: String, version: String) { get }
    var engines: [Engine] { get }

    func restart()
}
