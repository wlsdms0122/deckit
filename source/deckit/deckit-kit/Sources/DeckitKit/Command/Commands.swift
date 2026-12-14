//
//  Commands.swift
//  DeckitKit
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// Programs run on the login shell's PATH. `end` ends those running, and those asked after it fail at once.
@MainActor
public final class Commands {
    // MARK: - Property
    private let shell: LoginShell
    private var running: [ObjectIdentifier: CommandProcess] = [:]
    private var ended = false

    // MARK: - Initializer
    public init(_ shell: LoginShell) {
        self.shell = shell
    }

    // MARK: - Public
    // Runs `command`, a name found on the PATH or a full path, in the login shell's environment with `changes` over it
    // (a nil value removes the name), and answers what it wrote to standard output. Throws a `CommandFailure`:
    // `program` names the command in one that could not start.
    public func run(
        program: String,
        command: String,
        arguments: [String],
        changes: [String: String?] = [:],
        timeout: Duration = .seconds(15)
    ) async throws -> String {
        var environment = await shell.environment()
        for (name, value) in changes {
            environment[name] = value
        }
        guard !ended else { throw CommandFailure.failed(line: Self.failure(command, arguments), status: nil) }
        guard let executable = Self.executable(command, environment["PATH"] ?? "") else {
            throw CommandFailure.notStarted(program: program, reason: "\(command) is not found on the PATH")
        }
        let process = CommandProcess(executable: executable, arguments: arguments, environment: environment)
        let key = ObjectIdentifier(process)
        running[key] = process
        defer { running[key] = nil }
        let output: CommandOutput
        do {
            output = try await process.run(timeout: timeout)
        } catch {
            throw CommandFailure.notStarted(program: program, reason: error.localizedDescription)
        }
        guard output.succeeded else {
            let said = String(decoding: output.standardError, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let line = said.isEmpty ? Self.failure(command, arguments) : said
            throw CommandFailure.failed(line: Self.firstLine(line), status: output.status)
        }
        return String(decoding: output.standardOutput, as: UTF8.self)
    }

    public func end() {
        ended = true
        for process in running.values {
            process.end()
        }
    }

    // `command` as a file: a full path as it is, a name the first executable of that name on `path`.
    public static func executable(_ command: String, _ path: String) -> URL? {
        if command.contains("/") {
            return URL(fileURLWithPath: command)
        }
        return path.split(separator: ":")
            .map { URL(fileURLWithPath: String($0)).appendingPathComponent(command) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    // MARK: - Private
    private static func failure(_ command: String, _ arguments: [String]) -> String {
        firstLine((["Command failed:", command] + arguments).joined(separator: " "))
    }

    private static func firstLine(_ text: String) -> String {
        String(text.split(separator: "\n", omittingEmptySubsequences: false).first ?? "")
    }
}
