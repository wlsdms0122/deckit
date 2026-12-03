//
//  ModRun.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// A run of a mod, the `number`th, as the core and its page last told it: one object for as long as the run lasts, so
// whatever holds it reads it as it is now. `summary` is what it contributes as a person reads it and `contributions`
// what it contributes, as its page last reported them; `problem` the first one recorded against it, or why it failed
// or crashed; `failed` whether it failed or crashed rather than ending as asked; `refusal` what it is refused with at
// launch once it ended without launching or its mod is at the relaunch limit; `launchedAt` when it came to run;
// `relaunches` whether the runner loads the mod again once it has ended.
@MainActor
public final class ModRun {
    // MARK: - Property
    public let mod: String
    public let number: Int
    public private(set) var state: RunState = .launching
    public private(set) var summary: JSONValue?
    public private(set) var contributions: JSONValue?
    public private(set) var problem: String?
    public private(set) var failed = false
    public private(set) var refusal: CallError?
    public private(set) var launchedAt: Date?
    public internal(set) var relaunches: Bool

    // MARK: - Initializer
    init(mod: String, number: Int, relaunches: Bool) {
        self.mod = mod
        self.number = number
        self.relaunches = relaunches
    }

    // MARK: - Public
    // MARK: - Private
    // As the core told it.
    func update(_ run: Run, refusal: (any Refusal)?) {
        if run.state == .running && state != .running { launchedAt = Date() }
        state = run.state
        failed = run.failed
        problem = run.problem
        self.refusal = refusal.map(CallError.init)
    }

    // As its page reported it.
    func report(summary: JSONValue?, contributions: JSONValue? = nil) {
        if let summary { self.summary = summary }
        if let contributions { self.contributions = contributions }
    }
}
