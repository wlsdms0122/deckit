//
//  RunStream.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// A forge command whose standard output is read line by line as it comes, on the main actor: `ended` hears what it
// wrote to standard error, trimmed, and its exit status, none where a signal ended it.
@MainActor
final class RunStream {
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
    func start(
        line: @escaping @MainActor (String) -> Void,
        ended: @escaping @MainActor (String, Int32?) -> Void,
        failed: @escaping @MainActor (any Error) -> Void
    ) {
        let output = Pipe()
        let error = Pipe()
        process.standardOutput = output
        process.standardError = error
        let lines = LineReader(output.fileHandleForReading) { text in
            DispatchQueue.main.async { MainActor.assumeIsolated { line(text) } }
        }
        process.terminationHandler = { process in
            lines.finish()
            let said = String(decoding: error.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let status = process.terminationReason == .exit ? process.terminationStatus : nil
            DispatchQueue.main.async { MainActor.assumeIsolated { ended(said, status) } }
        }
        do {
            try process.run()
        } catch {
            failed(CommandFailure.notStarted(program: "forge", reason: error.localizedDescription))
        }
    }

    func end() {
        if process.isRunning { process.terminate() }
    }
}
