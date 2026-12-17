//
//  ShellSpace.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// A space, one desktop of the shell: `id` it is told under, the name it shows, its background where it has one, the
// ids of the seats in it and its windows, in their order.
public struct ShellSpace: Equatable, Sendable {
    // MARK: - Property
    public let id: String
    public let name: String
    public let background: String?
    public let seats: [String]
    public let windows: [ShellSpaceWindow]

    // MARK: - Initializer
    public init(id: String, name: String, background: String?, seats: [String], windows: [ShellSpaceWindow]) {
        self.id = id
        self.name = name
        self.background = background
        self.seats = seats
        self.windows = windows
    }
}
