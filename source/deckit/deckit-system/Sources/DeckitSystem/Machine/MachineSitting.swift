//
//  MachineSitting.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deckit

// Whoever is at the machine, asked whether `user` may sit: the answer, until the ask is cancelled.
@MainActor
public protocol MachineSitting: AnyObject {
    func ask(toSit user: User) async throws -> Bool
}
