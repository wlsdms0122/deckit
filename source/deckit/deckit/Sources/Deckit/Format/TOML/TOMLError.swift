//
//  TOMLError.swift
//  Deckit
//
//  Created by JSilver on 10/20/26.
//

import Foundation
import Deck

// What a text is refused with, by the line it is on.
public struct TOMLError: Error, Equatable {
    // MARK: - Property
    public let line: Int
    public let reason: String

    public var message: String {
        "line \(line): \(reason)"
    }

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
