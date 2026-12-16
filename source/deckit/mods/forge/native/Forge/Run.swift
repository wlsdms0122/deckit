//
//  Run.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// A run dispatched from here: `id` is forge's run id, `path` the workflow's, `status` forge's, `running` and then `ok`
// or `failed`, `step` the step of the run itself it last started, `output` what the workflow returned, and `error`
// forge's `{ type, message }`. Times are milliseconds since 1970.
struct Run {
    // MARK: - Property
    let id: String
    let path: Value
    let instance: String
    var status = "running"
    var step = Value.null
    let startedAt = Run.now()
    var endedAt: Double?
    var output = Value.null
    var error = Value.null

    var running: Bool { status == "running" }

    var value: Value {
        .object([
            "id": .string(id),
            "path": path,
            "instance": .string(instance),
            "status": .string(status),
            "step": step,
            "startedAt": .number(startedAt),
            "endedAt": endedAt.map(Value.number) ?? .null,
            "output": output,
            "error": error
        ])
    }

    // MARK: - Public
    // Ends it with forge's result, `{ status, output, error }`, a status of none failed.
    mutating func end(_ result: Value) {
        status = result.member("status")?.string ?? "failed"
        output = result.member("output") ?? .null
        error = result.member("error") ?? .null
        endedAt = Self.now()
    }

    // MARK: - Private
    private static func now() -> Double {
        (Date().timeIntervalSince1970 * 1000).rounded(.down)
    }
}
