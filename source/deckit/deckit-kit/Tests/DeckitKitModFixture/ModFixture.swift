//
//  ModFixture.swift
//  DeckitKitModFixture
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import DeckitKit

// A native mod for the tests of a native run, as its first argument says: it starts and stops (runs), its start
// throws (refuses), or it starts, then exits (crash).
final class ModFixture: NativeMod {
    // MARK: - Property
    private let mode = CommandLine.arguments.dropFirst().first ?? "runs"

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        switch mode {
        case "refuses":
            throw Refused()

        case "crash":
            Task {
                try await Task.sleep(for: .milliseconds(300))
                exit(3)
            }

        default:
            break
        }
    }

    override func stop() async {
        FileHandle.standardError.write(Data("stopped\n".utf8))
    }

    // MARK: - Private
}

private struct Refused: Error, CustomStringConvertible {
    var description: String { "it refuses" }
}

@main
struct Main {
    static func main() {
        NativeEntry.run(ModFixture.self)
    }
}
