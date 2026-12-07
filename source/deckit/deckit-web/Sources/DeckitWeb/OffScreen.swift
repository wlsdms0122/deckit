//
//  OffScreen.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// Input sent to a page off screen.
struct OffScreen: Error, CustomStringConvertible {
    var description: String { "a page off screen takes no input" }
}
