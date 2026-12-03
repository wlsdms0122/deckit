//
//  ChannelsTests.swift
//  DeckitWireTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import DeckitWire

// The channels as their protocol.js files declare them, read through what the build generates from them.
@Suite("Channels")
struct ChannelsTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a mod's record is read at once, by its key, by a mod's page")
    func recordReadIsAsDeclared() {
        // Given
        // When
        let sut = Channels.DeckitRecord.readRecord

        // Then
        #expect(
            sut == Channel(
                name: "deckit-shell:record-read",
                to: .main,
                fields: [Field("key", .string)],
                reply: true,
                sync: true,
                guard: .modPage
            )
        )
    }

    @Test("a seat's input lets every other key pass, by a mod's page granted deckit.seat")
    func restIsAField() {
        // Given
        // When
        let sut = Channels.DeckitSeat.input

        // Then
        #expect(
            sut.fields == [Field("event", .string), Field("type", .string), Field(Field.rest, .any, optional: true)]
        )
        #expect(sut.guard == .permission("deckit.seat"))
    }

    @Test("what main tells a page carries no fields and no guard")
    func toPageIsAsDeclared() {
        // Given
        // When
        let sut = Channels.MainProcess.event

        // Then
        #expect(sut.to == .page)
        #expect(sut.fields.isEmpty)
        #expect(sut.guard == nil)
    }

    @Test("a window's level picks its permission, and any other level none")
    func windowOpenPicksByLevel() throws {
        // Given
        guard case let .picker(sut)? = Channels.ShellWindow.open.guard else {
            Issue.record("window-open is guarded by no picker")
            return
        }

        // When
        let picked = ["overlay", "panel", "normal", "constructor", nil].map(sut.permission(of:))

        // Then
        #expect(picked == ["system.overlay-windows", "deckit.panel-windows", nil, nil, nil])
    }

    @Test("a chord's scope picks its permission, and what names none the scope app's")
    func keyTakePicksByScope() throws {
        // Given
        guard case let .picker(sut)? = Channels.ShellKey.take.guard else {
            Issue.record("key-take is guarded by no picker")
            return
        }

        // When
        let picked = ["app", "global", "other", nil].map(sut.permission(of:))

        // Then
        #expect(picked == ["deckit.app-keys", "system.global-keys", "deckit.app-keys", "deckit.app-keys"])
    }

    @Test("a file URL picks system.file-handlers by its scheme, and anything else none")
    func openPicksByScheme() throws {
        // Given
        guard case let .picker(sut)? = Channels.DeckitOpen.open.guard else {
            Issue.record("open is guarded by no picker")
            return
        }

        // When
        let picked = ["file:///Users/me/a.txt", "FILE://localhost/a", "https://example.com", "no address", nil]
            .map(sut.permission(of:))

        // Then
        #expect(picked == ["system.file-handlers", "system.file-handlers", nil, nil, nil])
    }

    @Test("each channel is declared once")
    func namesAreUnique() {
        // Given
        // When
        let names = Channels.all.map(\.name)

        // Then
        #expect(Set(names).count == names.count)
    }

    // MARK: - Private
}
