//
//  ActivityRun.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import DeckitKit

// A running mod's row in the Activity section, as the web's: a mod whose latest run launches, runs or terminates, its
// run's state where it is not running, how long it has run, whether it runs in the background, what is wrong with it,
// and what can be asked of it.
struct ActivityRun: Identifiable, Equatable {
    // MARK: - Property
    // The words of a run's state where it is not running.
    private static let stateWords = ["launching": "Starting", "terminating": "Stopping"]

    let id: String
    let name: String
    let isBackground: Bool
    // Its run's state, as `deckit.mods.runs()` answers it.
    let state: String
    let launchedAt: Date?
    // What is wrong with it: its run's problem, what its run was refused with at launch, and why deckit refused what
    // was last asked of it here.
    let problems: [String]
    // It owns an interface.
    let ownsInterface: Bool

    // The words of its state; empty while it runs.
    var stateText: String {
        Self.stateWords[state] ?? ""
    }

    var canRestart: Bool {
        state == "running"
    }

    var canQuit: Bool {
        state != "terminating"
    }

    // MARK: - Public
    // The mods of `list`, as `deckit.mods.list()` answers it, whose latest run of `runs`, as `deckit.mods.runs()`
    // answers them, launches, runs or terminates, in the list's order; `interfaces` as `deckit.mods.interfaces()`
    // answers them, `refusals` why deckit refused what was last asked of a mod here, by its id.
    static func runs(
        _ list: Value?,
        runs: Value?,
        interfaces: Value? = nil,
        refusals: [String: String] = [:]
    ) -> [ActivityRun] {
        guard case let .array(mods)? = list, case let .array(each)? = runs else { return [] }
        let owners: [String] = if case let .array(queues)? = interfaces {
            queues.compactMap { queue in queue.member("owner")?.string }
        } else {
            []
        }
        return mods.compactMap { entry in
            guard
                let id = entry.member("id")?.string,
                let run = each.first(where: { run in run.member("id")?.string == id }),
                let state = run.member("state")?.string,
                state != "notRunning"
            else { return nil }
            let manifest = entry.member("mod")
            let problems = [
                run.member("problem")?.string,
                run.member("refusal")?.member("message")?.string,
                refusals[id]
            ]
            return ActivityRun(
                id: id,
                name: manifest?.member("name")?.string ?? id,
                isBackground: manifest?.member("background")?.string != nil,
                state: state,
                launchedAt: run.member("launchedAt")?.number.map { milliseconds in
                    Date(timeIntervalSince1970: milliseconds / 1000)
                },
                problems: problems.compactMap { problem in problem }.filter { problem in !problem.isEmpty },
                ownsInterface: owners.contains(id)
            )
        }
    }

    // How long, in the largest unit that fits: `less than a minute`, `5 min`, `2 h 5 min`, `3 d 2 h`.
    static func elapsedText(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        if minutes < 1 { return "less than a minute" }
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours) h \(minutes % 60) min" }
        return "\(hours / 24) d \(hours % 24) h"
    }

    // The line under its name at `now`: whether it runs in the background and how long it has run, as a sentence.
    func line(at now: Date) -> String {
        let since = launchedAt.map { launched in Self.elapsedText(now.timeIntervalSince(launched)) }
        let line = [isBackground ? "In the background" : nil, since].compactMap { part in part }.joined(separator: ", ")
        return line.prefix(1).uppercased() + line.dropFirst()
    }
}
