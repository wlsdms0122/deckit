//
//  ModsCatalog.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem

// What the shell reads and asks of deckit: the mods as the core last read them, a file of a mod's bundle, each mod's
// latest run with its page, a launch and a quit, and each change of the mods or their runs.
@MainActor
protocol ModsCatalog: AnyObject {
    func list() async throws -> [Mod]
    func readFile(_ path: String, in mod: String) async throws -> String?
    func runs() async throws -> [(run: ModRun, page: (any Page)?)]
    func launch(_ id: String) async throws
    func quit(_ id: String) async throws
    func onChange(_ listener: @escaping () -> Void) async throws -> () -> Void
}
