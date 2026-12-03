//
//  FakeMaker.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit
@testable import DeckitSystem

// Makes a FakePage for each mod that loads as a mod's page does: it asks what it runs, then says it started, or that
// it did not, and answers its end when asked.
@MainActor
final class FakeMaker: PageMaker {
    var pages: [String: [FakePage]] = [:]
    var loaded: [String: JSONValue] = [:]
    var starts: [String: Bool] = [:]
    var answersStop: [String: Bool] = [:]

    func page(for mod: Mod) -> any Page {
        let id = mod.manifest.id
        let page = FakePage()
        page.loaded = { [weak self] page in
            Task { @MainActor in
                let answer = await page.ask("deckit-shell:mod-load", sync: true)
                self?.loaded[id] = answer.members?["value"]
                guard let run = answer.members?["value"]?.members?["run"] else { return }
                if self?.starts[id] ?? true {
                    page.tell("deckit-shell:mod-started", .object([
                        "run": run,
                        "contributions": .object(["exportedIn": .object([:]), "awaits": .object([:])]),
                        "summary": .object([:])
                    ]))
                } else {
                    page.tell("deckit-shell:mod-problem", .object(["run": run, "problem": .string("it threw")]))
                    page.tell("deckit-shell:mod-not-started", .object(["run": run, "problem": .string("it threw")]))
                }
            }
        }
        page.heard = { [weak self] page, message in
            guard message.members?["channel"] == .string("deckit-shell:mod-stop"), self?.answersStop[id] ?? true else {
                return
            }
            page.answer(message, with: ["value": .null])
        }
        pages[id, default: []].append(page)

        return page
    }
}
