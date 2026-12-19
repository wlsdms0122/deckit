//
//  ModStorageTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import WebKit
@testable import DeckitWeb

// A mod's storage counted, written by a page of its store, erased, under a key of the test's own, in pages never shown.
@MainActor
@Suite(.serialized)
struct ModStorageTests {
    // MARK: - Test
    @Test(.timeLimit(.minutes(1)))
    func aModsStorageIsCountedAndErased() async throws {
        let storage = ModStorage(key: UUID().uuidString, id: "test")
        #expect(try await storage.count(of: "m") == 0)

        try await storage.write(["a", "b"], of: "m")
        #expect(try await storage.count(of: "m") == 2)
        #expect(try await storage.count(of: "n") == 0)

        try await storage.clear(of: "m")
        #expect(try await storage.count(of: "m") == 0)
        try await storage.clear(of: "m")
        try await storage.clear(of: "n")
        try await storage.clear(of: "never-made")
    }

    @Test
    func aModsStoreIsNamedAsAModPagesIs() {
        #expect(
            ModStorage(key: "key", id: "id").store(of: "mod")
                == ModPage.store(key: "key", name: "deckit:id:deckit://mod.mod")
        )
    }
}
