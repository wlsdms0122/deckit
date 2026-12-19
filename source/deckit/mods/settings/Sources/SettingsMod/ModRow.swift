//
//  ModRow.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A mod's row in the Mods section, as the web's: its name, its version, what a mod not running is doing, what is wrong
// with it, and what it shows opened.
struct ModRow: Identifiable, Equatable {
    // MARK: - Property
    // The version shown where a mod declares none.
    static let noVersion = "–"
    // What a mod that loads but is not running is doing, by its run's state.
    private static let stateWords = ["launching": "starting", "terminating": "stopping", "notRunning": "stopped"]

    let id: String
    let name: String
    let version: String
    // What it is doing where it is not running, or why it is not loaded; empty where it runs.
    let note: String
    // What is wrong with it; empty where nothing is.
    let failure: String
    // It has a run to restart.
    let isRunning: Bool
    // It was installed, so it can be removed here.
    let isInstalled: Bool
    // What its row shows opened.
    let details: ModDetails

    // What is wrong with the interfaces it uses, said quietly as the web's note: a use that reaches no one stops
    // nothing. Empty where nothing is.
    var usesNote: String {
        details.uses.map(\.problem).filter { problem in !problem.isEmpty }.joined(separator: "\n")
    }

    // MARK: - Public
    // The rows of what `deckit.mods.list()` answers, in its order, each with its run of `runs` as
    // `deckit.mods.runs()` answers them, the interfaces it uses of `interfaces` as `deckit.mods.interfaces()` answers
    // them and the schemes it opens of `schemes` as `deckit/urls` `list()` answers them under `schemes`; an entry with
    // no id is left out.
    static func rows(_ list: Value?, runs: Value? = nil, interfaces: Value? = nil, schemes: Value? = nil) -> [ModRow] {
        guard case let .array(mods)? = list else { return [] }
        var runOf: [String: Value] = [:]
        if case let .array(each)? = runs {
            for run in each {
                guard let id = run.member("id")?.string else { continue }
                runOf[id] = run
            }
        }
        return mods.compactMap { entry in
            entry.member("id")?.string.flatMap { id in
                row(entry, id: id, run: runOf[id], interfaces: interfaces, schemes: schemes)
            }
        }
    }

    // MARK: - Private
    // The row of the list's `entry`: its manifest under `mod`, what is wrong where it is refused or its run is not
    // running, else the problem of the running one.
    private static func row(_ entry: Value, id: String, run: Value?, interfaces: Value?, schemes: Value?) -> ModRow {
        let manifest = entry.member("mod")
        let state = run?.member("state")?.string ?? ""
        let summary = run?.member("summary")
        let isLive = state == "running" || (summary != nil && summary != .null)
        let failure = isLive
            ? run?.member("problem")?.string ?? ""
            : entry.member("refusal")?.member("message")?.string
                ?? run?.member("problem")?.string
                ?? run?.member("refusal")?.member("message")?.string
                ?? ""
        let note = isLive || !failure.isEmpty ? "" : stateWords[state.isEmpty ? "notRunning" : state] ?? ""
        return ModRow(
            id: id,
            name: manifest?.member("name")?.string ?? id,
            version: manifest?.member("version")?.string ?? noVersion,
            note: note,
            failure: failure,
            isRunning: !state.isEmpty,
            isInstalled: entry.member("installed") == .bool(true),
            details: ModDetails(
                manifest: manifest,
                folder: entry.member("folder")?.string,
                summary: isLive ? summary : nil,
                uses: ModUse.uses(of: id, in: interfaces),
                openings: ModOpening.openings(of: id, in: schemes)
            )
        )
    }
}
