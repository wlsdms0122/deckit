//
//  PageMaker.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deckit

// What makes a mod's page, not loaded yet, for the runner to open its sandbox with.
@MainActor
public protocol PageMaker: AnyObject {
    func page(for mod: Mod) -> any Page
}
