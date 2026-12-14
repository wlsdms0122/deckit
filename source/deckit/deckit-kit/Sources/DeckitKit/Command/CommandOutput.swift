//
//  CommandOutput.swift
//  DeckitKit
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// What a command that ran wrote, and how it ended: `status` is its exit status, none where a signal ended it.
struct CommandOutput: Sendable {
    // MARK: - Property
    let standardOutput: Data
    let standardError: Data
    let status: Int32?

    var succeeded: Bool { status == 0 }
}
