//
//  ShellSpaceWindow.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// A window in a space: `id` it is moved by, the id of the mod it is of, and its frame in the space's points.
public struct ShellSpaceWindow: Equatable, Sendable {
    // MARK: - Property
    public let id: Int
    public let mod: String
    public let frame: CGRect

    // MARK: - Initializer
    public init(id: Int, mod: String, frame: CGRect) {
        self.id = id
        self.mod = mod
        self.frame = frame
    }
}
