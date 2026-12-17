//
//  ShellSeat.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// A seat, one person at the shell: `id` it is told under, the name and colour it shows, whether it is idle, and
// whether the host window shows its view.
public struct ShellSeat: Equatable, Sendable {
    // MARK: - Property
    public let id: String
    public let name: String
    public let colour: String
    public let idle: Bool
    public let following: Bool

    // MARK: - Initializer
    public init(id: String, name: String, colour: String, idle: Bool, following: Bool) {
        self.id = id
        self.name = name
        self.colour = colour
        self.idle = idle
        self.following = following
    }
}
