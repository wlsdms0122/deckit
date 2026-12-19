//
//  WireTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import Deck
@testable import DeckitKit

// A value on a connection's wire, as a page's end writes and reads `{ value, references }`.
@Suite("Wire")
struct WireTests {
    @Test("a function crosses as its number at its path, and comes back as the reference for it")
    func functions() throws {
        let first = Function { _ in .null }
        let second = Function { _ in .null }
        let value: Value = .object(["a": .function(first), "b": .array([.number(1), .function(second)])])
        var handed: [Function] = []
        let described = try value.described { function in
            handed.append(function)
            return handed.count
        }
        let expected = #"{"value":{"b":[1,null]},"references":[[["a"],1],[["b",1],2]]}"#
        #expect(described == (try JSONValue(data: Data(expected.utf8))))

        let references = [Function { _ in .null }, Function { _ in .null }]
        let read = Value.materialized(described) { references[$0 - 1] }
        #expect(read == .object(["a": .function(references[0]), "b": .array([.number(1), .function(references[1])])]))
    }

    @Test("a command's press is released once its function answers, and at once where it has none")
    func commandPress() async {
        let heard = CallHeard()
        let press = CommandPress(.object(["released": .function(Function { _ in
            await heard.mark()
            return .null
        })]))
        await press.released()
        #expect(await heard.isMarked)
        await CommandPress(nil).released()
        await CommandPress(.object([:])).released()
    }

    @Test("a change listener hears each change until its off, and no more after it")
    @MainActor
    func changeOff() {
        let listeners = ChangeListeners()
        var heard = 0
        var kept = 0
        let off = listeners.listen { heard += 1 }
        _ = listeners.listen { kept += 1 }
        listeners.tell()
        off()
        listeners.tell()
        #expect(heard == 1)
        #expect(kept == 2)
        listeners.clear()
        listeners.tell()
        #expect(kept == 2)
    }

    @Test("a number that is not finite does not cross, and a function is no value where values alone go")
    func refused() {
        #expect(throws: DeckitError.self) { try Value.array([.number(.infinity)]).described { _ in 0 } }
        #expect(Value.array([.function(Function { _ in .null })]).problem == "a function is not a value")
    }

    @Test("a refusal is described in its own words")
    func refusalDescribed() {
        let refusal: any Error = DeckitError(stage: "call", kind: "MANIFEST", "no manifest.toml in /picked/photos")
        #expect(refusal.localizedDescription == "no manifest.toml in /picked/photos")
    }
}
