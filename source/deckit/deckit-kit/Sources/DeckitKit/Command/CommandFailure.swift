//
//  CommandFailure.swift
//  DeckitKit
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// Why a command answered nothing: it could not start, or it ended in failure.
public enum CommandFailure: Error, Equatable, Sendable, CustomStringConvertible {
    // `program` names the command, `reason` says why it could not start.
    case notStarted(program: String, reason: String)
    // The first line of what it wrote to standard error, or of how it ended where it wrote none, and its exit status,
    // none where a signal or the time limit ended it.
    case failed(line: String, status: Int32?)

    // MARK: - Property
    public var description: String {
        switch self {
        case let .notStarted(program, reason):
            "\(program) could not be run: \(reason)"
        case let .failed(line, _):
            line
        }
    }
}
