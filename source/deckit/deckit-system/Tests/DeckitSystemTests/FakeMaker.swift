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

// Makes a FakePage for each mod that loads as a mod's page does: it asks what it runs, then says it started with the
// exports the test says it opened, or that it did not, and answers its end when asked, and what else it is asked as
// the test says.
@MainActor
final class FakeMaker: PageMaker {
    var pages: [String: [FakePage]] = [:]
    var loaded: [String: JSONValue] = [:]
    var starts: [String: Bool] = [:]
    var answersStop: [String: Bool] = [:]
    // The lifecycle the mod `id` opened its exports in, by the name they are reached by.
    var exportedIn: [String: [String: Int]] = [:]
    // What the page of the mod `id` answers a question main asks it, other than its end, or nil for none.
    var answer: (_ id: String, _ question: JSONValue) -> [JSONName: JSONValue]? = { _, _ in nil }

    func page(for mod: Mod) -> any Page {
        let id = mod.manifest.id
        let page = FakePage()
        page.loaded = { [weak self] page in
            Task { @MainActor in
                let answer = await page.ask("deckit-shell:mod-load", sync: true)
                self?.loaded[id] = answer.members?["value"]
                guard let run = answer.members?["value"]?.members?["run"] else { return }
                if self?.starts[id] ?? true {
                    let exported = (self?.exportedIn[id] ?? [:]).reduce(into: [JSONName: JSONValue]()) { all, one in
                        all[JSONName(one.key)] = .number(Double(one.value))
                    }
                    page.tell("deckit-shell:mod-started", .object([
                        "run": run,
                        "contributions": .object(["exportedIn": .object(exported), "awaits": .object([:])]),
                        "summary": .object([:])
                    ]))
                } else {
                    page.tell("deckit-shell:mod-problem", .object(["run": run, "problem": .string("it threw")]))
                    page.tell("deckit-shell:mod-not-started", .object(["run": run, "problem": .string("it threw")]))
                }
            }
        }
        page.heard = { [weak self] page, message in
            guard let self, message.members?["id"] != nil else { return }
            if message.members?["channel"] == .string("deckit-shell:mod-stop") {
                if answersStop[id] ?? true { page.answer(message, with: ["value": .null]) }
            } else if let answer = answer(id, message) {
                page.answer(message, with: answer)
            }
        }
        pages[id, default: []].append(page)

        return page
    }
}
