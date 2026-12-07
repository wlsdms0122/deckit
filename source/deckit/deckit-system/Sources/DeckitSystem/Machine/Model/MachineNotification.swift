//
//  MachineNotification.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// A notification as a mod asks it shown: `silent` shows it with no sound.
public struct MachineNotification: Equatable, Sendable {
    // MARK: - Property
    public let title: String
    public let body: String
    public let silent: Bool

    // MARK: - Initializer
    public init(title: String, body: String, silent: Bool) {
        self.title = title
        self.body = body
        self.silent = silent
    }

    // MARK: - Public
    // MARK: - Private
}
