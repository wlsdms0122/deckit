//
//  ProcessRelay.swift
//  DeckitNative
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import DeckitWire

// What the process's threads hand on, set once the page that hears it has the process.
@MainActor
final class ProcessRelay: Sendable {
    // MARK: - Property
    var heard: ((Envelope) -> Void)?
    var ended: (() -> Void)?
}
