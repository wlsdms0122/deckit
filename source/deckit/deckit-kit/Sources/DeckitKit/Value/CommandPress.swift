//
//  CommandPress.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// The press a command runs on, as deckit/commands hands it to `runCommand` after the args: `{ released }`, a function
// that answers once the chord held for the run is let go. `released()` waits for that, and answers at once where the
// run came from no chord held.
public struct CommandPress: Sendable {
    // MARK: - Property
    private let release: Function?

    // MARK: - Initializer
    public init(_ value: Value?) {
        guard case let .object(members)? = value, case let .function(release)? = members["released"] else {
            self.release = nil
            return
        }
        self.release = release
    }

    // MARK: - Public
    public func released() async {
        _ = try? await release?.call([])
    }
}
