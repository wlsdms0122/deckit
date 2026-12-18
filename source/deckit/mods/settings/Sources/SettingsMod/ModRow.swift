//
//  ModRow.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A mod's row in the Mods section, as the web's: its name, its version, what a mod not running is doing, and what is
// wrong with it.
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

    // MARK: - Public
    // The rows of what `deckit.mods.list()` answers, in its order; an entry with no id is left out.
    static func rows(_ list: Value?) -> [ModRow] {
        guard case let .array(mods)? = list else { return [] }
        return mods.compactMap(row)
    }

    // MARK: - Private
    private static func row(_ mod: Value) -> ModRow? {
        guard let id = mod.member("id")?.string else { return nil }
        let failed = mod.member("failed") == .bool(true)
        let notLoaded = mod.member("notLoaded")?.string ?? ""
        let state = mod.member("state")?.string ?? ""
        let failure = [failed ? notLoaded : "", mod.member("problem")?.string ?? ""]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        return ModRow(
            id: id,
            name: mod.member("name")?.string ?? id,
            version: mod.member("version")?.string ?? noVersion,
            note: failed ? "" : notLoaded.isEmpty ? stateWords[state] ?? "" : notLoaded,
            failure: failure,
            isRunning: !state.isEmpty
        )
    }
}
