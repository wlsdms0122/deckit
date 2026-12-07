//
//  RegionTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
@testable import Deck
@testable import Deckit
@testable import DeckitSystem
@testable import DeckitShell

@Suite("Region")
@MainActor
struct RegionTests {
    @Test("a mod that does not load is no child and has none")
    func notLoaded() {
        // Given
        let sut = [
            Self.mod("dash", provides: ["dash/boards"]),
            Self.mod("broken", provides: ["dash/boards"], named: "dash/boards", owner: "dash", problem: "no main.js")
        ]

        // When
        var regions = RegionTable<ObjectIdentifier>()
        regions.kin = Region.kin(sut)

        // Then
        #expect(regions.kin.map(\.id) == ["dash"])
        #expect(regions.interfaceOf("broken") == nil && regions.parentOf("broken") == nil)
        #expect(regions.childrenOf("broken").isEmpty)
    }

    @Test("the owner of the interface its view names is no child, and a child with no parent is still a child")
    func ownerOfItsOwn() {
        // Given
        let sut = Self.mod("tool", provides: ["dash/tools"], named: "dash/tools", owner: "tool")

        // When
        let kin = Region.kin([sut])

        // Then
        #expect(kin.first?.parent == nil)
        #expect(kin.first?.interface == "dash/tools")
    }

    @Test("a child that does not run launches, and one that runs or loads again does not")
    func launched() throws {
        // Given
        let sut = ModRun(mod: "board", number: 1, relaunches: false)
        var run = Run(principal: "board", number: 1)

        // When
        let running = Region.launched(sut)
        _ = try run.didFailToLaunch("no main.js")
        sut.update(run, refusal: nil)
        let ended = Region.launched(sut)
        sut.relaunches = true
        let reloading = Region.launched(sut)

        // Then
        #expect(!Region.launched(nil))
        #expect(running && !ended && reloading)
    }

    // MARK: - Private
    // Mod `id` providing `provides`, its view naming `named` as its parent, which it uses at major 1, owned by `owner`.
    private static func mod(
        _ id: String,
        provides: [String],
        named: String? = nil,
        owner: String? = nil,
        problem: String? = nil
    ) -> Mod {
        let folder = URL(filePath: "/mods/\(id)")
        let manifest = Manifest(
            id: id,
            namesID: true,
            name: id.uppercased(),
            version: nil,
            api: nil,
            main: nil,
            background: nil,
            provides: Dictionary(uniqueKeysWithValues: provides.map { named in (named, [1]) }),
            uses: named.map { named in [named: 1] } ?? [:],
            permissions: [],
            contributes: [:],
            fields: named.map { named in ["view": .object(["parent": .string(named)])] } ?? [:]
        )
        return Mod(
            manifest: manifest,
            folder: folder,
            data: folder,
            installed: true,
            shipped: false,
            system: false,
            problem: problem.map { problem in CallError(problem) },
            hides: [],
            revision: id,
            uses: named.map { named in
                [InterfaceUse(interface: named, major: 1, owner: owner, name: owner, problem: nil)]
            } ?? [],
            entry: nil
        )
    }
}
