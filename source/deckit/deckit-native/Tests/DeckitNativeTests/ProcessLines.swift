//
//  ProcessLines.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import os

// The lines the native processes wrote, each after its mod's id, kept from the threads that read them.
final class ProcessLines: Sendable {
    // MARK: - Property
    var all: [String] {
        lines.withLock { $0 }
    }

    private let lines = OSAllocatedUnfairLock<[String]>(initialState: [])

    // MARK: - Public
    func add(_ name: String, _ line: String) {
        lines.withLock { $0.append("\(name): \(line)") }
    }
}
