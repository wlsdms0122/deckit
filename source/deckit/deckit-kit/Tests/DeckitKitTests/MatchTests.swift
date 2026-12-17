//
//  MatchTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import Testing
@testable import DeckitKit

// The kit's matching finds as the SDK's (deckit-sdk/match/match.js) does: each case's tier, score and letters are
// what `match(text, query)` gives there.
@Suite("Match")
struct MatchTests {
    // MARK: - Public
    @Test(
        "a query finds a name as the SDK's matching does",
        arguments: [
            MatchCase("Report Tool", "rt", .word, 48, [0, 7]),
            MatchCase("브라우저", "블", .prefix, 999.6, [0, 1]),
            MatchCase("캘린더", "ㅋㄹ", .prefix, 999.7, [0, 1]),
            MatchCase("Settings", "stg", .spread, 54, [0, 2, 6]),
            MatchCase("Sticky Notes", "notes", .word, 991.8, [7, 8, 9, 10, 11]),
            MatchCase("Window Switcher", "win sw", .word, 1990, [0, 1, 2, 7, 8]),
            MatchCase("Sticky Notes", "sticky notes", .exact, 1997.6, Array(0...11)),
            MatchCase("Window Switcher", "window switcher", .exact, 1997, Array(0...14))
        ]
    )
    func finds(_ given: MatchCase) {
        let found = Match.find(given.text, given.query)
        #expect(found == MatchFound(tier: given.tier, raw: given.tier, score: given.score, at: given.at))
    }

    @Test("what is not in a text in order finds nothing")
    func none() {
        #expect(Match.find("Settings", "zzz") == nil)
        #expect(Match.find("Settings", "set z") == nil)
        #expect(Match.find("Settings", "  ") == nil)
    }
}
