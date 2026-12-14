//
//  BrainPlace.swift
//  Bot
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// Where the settings say llmemory and the brain are, or why they do not hold. A command left empty is the one on
// the login shell's PATH, and `~` at the start of a path is the home folder.
enum BrainPlace: Equatable {
    case served(command: String, home: String)
    case problem(String)

    // MARK: - Initializer
    // `configuration` is `{ llmemory, brain }`.
    init(_ configuration: Value) {
        let brain = configuration.member("brain")?.string ?? ""
        let llmemory = configuration.member("llmemory")?.string ?? ""
        let home = Self.expand(brain)
        guard !home.isEmpty else {
            self = .problem("the brain's folder is not set: give it in Settings")
            return
        }
        guard home.hasPrefix("/") else {
            self = .problem("the brain's folder is not a full path: \(brain)")
            return
        }
        let command = Self.expand(llmemory).isEmpty ? "llmemory" : Self.expand(llmemory)
        guard command.contains("/") else {
            self = .served(command: command, home: Self.resolve(home))
            return
        }
        guard command.hasPrefix("/") else {
            self = .problem("the llmemory command is not a name or a full path: \(llmemory)")
            return
        }
        self = .served(command: Self.resolve(command), home: Self.resolve(home))
    }

    // MARK: - Private
    private static func expand(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed == "~" || trimmed.hasPrefix("~/") else { return trimmed }
        return (ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()) + trimmed.dropFirst()
    }

    private static func resolve(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }
}
