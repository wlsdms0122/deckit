//
//  SetupTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deck
@testable import DeckitSystem

// The layers stacked over deckit on each mod's page, and what each keeps of a mod outside deckit.
@MainActor
@Suite("Setup")
struct SetupTests {
    // MARK: - Property
    private let sut: Setup

    // MARK: - Initializer
    init() {
        let identity = Identity()
        let folder = FileManager.default.temporaryDirectory.appending(path: "setup-tests-\(UUID().uuidString)")
        sut = Setup(passage: Passage(identity: identity, log: Log(folder: folder, name: "test")), identity: identity)
    }

    // MARK: - Test
    @Test("the layers are stacked once for a name, in order, each with what it keeps of a mod outside deckit")
    func stackedKeeps() async throws {
        // Given
        var erased: [String] = []
        let keeps = Layer.Keeps(kept: { id in id == "a" }, erase: { id in erased.append(id) })

        // When
        sut.stack(Layer(name: "web", keeps: keeps))
        sut.stack(Layer(name: "shell"))
        sut.stack(Layer(name: "web"))
        let stacked = sut.stacked()
        let web = try #require(stacked.first?.keeps)
        let kept = [await web.kept("a"), await web.kept("b")]
        try await web.erase("a")

        // Then
        #expect(stacked.map(\.name) == ["web", "shell"])
        #expect(stacked.last?.keeps == nil)
        #expect(kept == [true, false])
        #expect(erased == ["a"])
    }
}
