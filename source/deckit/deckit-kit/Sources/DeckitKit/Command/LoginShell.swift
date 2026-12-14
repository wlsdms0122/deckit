//
//  LoginShell.swift
//  DeckitKit
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// The PATH of the person's login shell, asked once: an app the system opens has only the system's, and the commands,
// and those they run in turn, are found on the login shell's.
@MainActor
public final class LoginShell {
    // MARK: - Property
    private static let mark = "__deckit_path__"
    private static let limit: Duration = .seconds(8)

    private var asking: CommandProcess?
    private var asked: Task<String?, Never>?

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    // This process's environment, on the login shell's PATH when the shell answers.
    public func environment() async -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        if let path = await path() {
            environment["PATH"] = path
        }
        return environment
    }

    // Ends the shell while it is still asked.
    public func end() {
        asking?.end()
    }

    // MARK: - Private
    private func path() async -> String? {
        if let asked {
            return await asked.value
        }
        let task = Task { await ask() }
        asked = task
        return await task.value
    }

    private func ask() async -> String? {
        let given = ProcessInfo.processInfo.environment["SHELL"] ?? ""
        let process = CommandProcess(
            executable: URL(fileURLWithPath: given.isEmpty ? "/bin/zsh" : given),
            arguments: ["-lic", "printf '\(Self.mark)%s\(Self.mark)' \"$PATH\""],
            environment: ProcessInfo.processInfo.environment
        )
        asking = process
        defer { asking = nil }
        guard let output = try? await process.run(timeout: Self.limit), output.succeeded else { return nil }
        let parts = String(decoding: output.standardOutput, as: UTF8.self).components(separatedBy: Self.mark)
        guard parts.count >= 3 else { return nil }
        let path = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }
}
