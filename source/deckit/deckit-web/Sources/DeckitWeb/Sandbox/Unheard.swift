//
//  Unheard.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// An ask of a page no delegate hears.
public struct Unheard: Error, CustomStringConvertible {
    public let channel: String
    public var description: String { "no \(channel)" }
}
