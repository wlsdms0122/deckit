//
//  Turns.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import DeckitKit

// The control of each instance, one job after another: an operation asked again while it is under way answers what
// the one under way answers.
@MainActor
final class Turns {
    // MARK: - Property
    private var last: [String: Task<Value, any Error>] = [:]
    private var underWay: [String: Task<Value, any Error>] = [:]

    // MARK: - Public
    func take(
        _ instance: String,
        _ operation: String,
        _ job: @escaping @MainActor () async throws -> Value
    ) async throws -> Value {
        let key = instance + "|" + operation
        if let step = underWay[key] { return try await step.value }
        let previous = last[instance]
        let step = Task { @MainActor in
            _ = try? await previous?.value
            return try await job()
        }
        last[instance] = step
        underWay[key] = step
        defer {
            underWay[key] = nil
            if last[instance] == step { last[instance] = nil }
        }
        return try await step.value
    }
}
