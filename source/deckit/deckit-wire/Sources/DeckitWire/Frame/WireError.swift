//
//  WireError.swift
//  DeckitWire
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// Why what came on a connection is refused.
public enum WireError: Error, Equatable, Sendable {
    // A line longer than its reader's limit.
    case lineTooLong
    // A line that is not an envelope.
    case notEnvelope
}
