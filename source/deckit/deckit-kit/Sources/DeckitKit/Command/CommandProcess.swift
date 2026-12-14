//
//  CommandProcess.swift
//  DeckitKit
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// One run of a program, its standard input empty, ended by `end` or as its time limit passes.
@MainActor
final class CommandProcess {
    // MARK: - Property
    private let process = Process()

    // MARK: - Initializer
    init(executable: URL, arguments: [String], environment: [String: String]) {
        process.executableURL = executable
        process.arguments = arguments
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
    }

    // MARK: - Public
    // Throws where the program could not start.
    func run(timeout: Duration) async throws -> CommandOutput {
        let output = Pipe()
        let error = Pipe()
        process.standardOutput = output
        process.standardError = error
        let (ended, ending) = AsyncStream<Void>.makeStream()
        process.terminationHandler = { _ in ending.finish() }
        try process.run()
        let limit = Task { [weak self] in
            try await Task.sleep(for: timeout)
            self?.end()
        }
        defer { limit.cancel() }
        async let written = Self.read(output.fileHandleForReading)
        async let said = Self.read(error.fileHandleForReading)
        let standardOutput = await written
        let standardError = await said
        for await _ in ended {}
        return CommandOutput(
            standardOutput: standardOutput,
            standardError: standardError,
            status: process.terminationReason == .exit ? process.terminationStatus : nil
        )
    }

    func end() {
        guard process.isRunning else { return }
        process.terminate()
    }

    // MARK: - Private
    private nonisolated static func read(_ handle: FileHandle) async -> Data {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                continuation.resume(returning: handle.readDataToEndOfFile())
            }
        }
    }
}
