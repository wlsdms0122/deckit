//
//  ShellSpacesTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitShell

// The spaces as a mod's page with deckit.spaces asks for them, over the shell's channels in the passage, of the
// desktop's spaces, the local seat told under the id "1".
@Suite("ShellSpaces")
@MainActor
struct ShellSpacesTests {
    // MARK: - Property
    private let identity = Identity()
    private let passage: Passage
    private let desktop: Desktop
    private let page = ModPage()
    private let sut: ShellSpaces

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "spaces-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        sut = ShellSpaces(desktop: desktop, idOf: { seat in seat == Desktop.local ? "1" : nil }) { _ in "a" }
        try sut.bind(passage.layerChannels)
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: ["deckit.spaces"]))
        desktop.open(
            1,
            mod: "a",
            name: "w1",
            page: nil,
            size: Size(width: 200, height: 200),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "",
            activates: true
        )
    }

    // MARK: - Test
    @Test("the member answers the spaces, a seat in each by the id it is told under and each window by its id")
    func read() async throws {
        // Given
        let frame = try #require(desktop.spacesNow().spaces.first?.windows.first?.frame)
        let size = desktop.spacesNow().size

        // When
        let read = await page.ask(Channels.ShellSpaces.read.name)

        // Then
        let window: JSONValue = .object([
            "id": .number(1),
            "mod": .string("a"),
            "frame": .object([
                "x": .number(frame.x),
                "y": .number(frame.y),
                "width": .number(frame.width),
                "height": .number(frame.height)
            ])
        ])
        let space: JSONValue = .object([
            "id": .string("1"),
            "name": .string("Desktop"),
            "background": .null,
            "seats": .array([.string("1")]),
            "windows": .array([window])
        ])
        #expect(
            read["value"] == .object([
                "spaces": .array([space]),
                "size": .object(["width": .number(size.width), "height": .number(size.height)])
            ]),
            "the member answers the spaces, a seat in each by the id it is told under and each window by its id"
        )
    }

    @Test("a request answers the spaces once it is done, and a page that watches is told the change")
    func added() async {
        // Given
        _ = await page.ask(Channels.ShellSpaces.watch.name)
        await settle()
        let before = heard()

        // When
        let added = await page.ask(Channels.ShellSpaces.add.name, .object(["name": .string("Work")]))
        await settle()

        // Then
        #expect(
            Self.column(added, "name") == ["Desktop", "Work"] && heard() == before + 1,
            "a request answers the spaces once it is done, and a page that watches is told the change"
        )
    }

    @Test("a window is moved to a space, and the seat the mod acts for, the local one, goes there")
    func wentWith() async {
        // Given
        _ = await page.ask(Channels.ShellSpaces.add.name, .object(["name": .string("Work")]))

        // When
        let moved = await page.ask(
            Channels.ShellSpaces.moveWindow.name,
            .object(["window": .number(1), "space": .string("2")])
        )
        let went = await page.ask(Channels.ShellSpaces.go.name, .object(["space": .string("2")]))

        // Then
        #expect(
            Self.counts(moved, "windows") == [0, 1] && Self.counts(went, "seats") == [0, 1],
            "a window is moved to a space, and the seat the mod acts for, the local one, goes there"
        )
    }

    @Test("an id no space or no window has is refused NOT_FOUND, and the one space there is is not removed")
    func refused() async {
        // Given
        _ = await page.ask(Channels.ShellSpaces.add.name, .object(["name": .string("Work")]))

        // When
        let asked: [(Channel, JSONValue)] = [
            (Channels.ShellSpaces.remove, .object(["space": .string("9")])),
            (Channels.ShellSpaces.rename, .object(["space": .string("9"), "name": .string("X")])),
            (Channels.ShellSpaces.reorder, .object(["spaces": .array([.string("2")])])),
            (Channels.ShellSpaces.reorder, .object(["spaces": .array([.string("2"), .string("9")])])),
            (Channels.ShellSpaces.moveWindow, .object(["window": .number(7), "space": .string("1")])),
            (Channels.ShellSpaces.go, .object(["space": .string("9")]))
        ]
        var refusals: [String] = []
        for (channel, payload) in asked { await refusals.append(Self.refusal(page.ask(channel.name, payload))) }
        _ = await page.ask(Channels.ShellSpaces.reorder.name, .object(["spaces": .array([.string("2"), .string("1")])]))
        _ = await page.ask(Channels.ShellSpaces.remove.name, .object(["space": .string("2")]))
        let only = await page.ask(Channels.ShellSpaces.remove.name, .object(["space": .string("1")]))
        let read = await page.ask(Channels.ShellSpaces.read.name)

        // Then
        #expect(
            refusals == Array(repeating: "call NOT_FOUND", count: 6) && Self.refusal(only) == "call REFUSED"
                && Self.column(read, "id") == ["1"] && Self.counts(read, "windows") == [1],
            "an id no space or no window has is refused NOT_FOUND, and the one space there is is not removed"
        )
    }

    // MARK: - Private
    // The pages told run as tasks of the main actor: each runs to its end before this does.
    private func settle() async {
        for _ in 0 ..< 20 { await Task.yield() }
    }

    // How many times the page was told on the channel `changed`.
    private func heard() -> Int {
        page.told.filter { told in told["channel"]?.string == Channels.ShellSpaces.changed.name }.count
    }

    private static func spaces(_ answer: JSONValue) -> [JSONValue] {
        guard case let .array(spaces) = answer["value"]?["spaces"] else { return [] }

        return spaces
    }

    private static func column(_ answer: JSONValue, _ name: String) -> [String] {
        spaces(answer).compactMap { space in space[name]?.string }
    }

    private static func counts(_ answer: JSONValue, _ name: String) -> [Int] {
        spaces(answer).map { space in
            guard case let .array(items)? = space[name] else { return -1 }

            return items.count
        }
    }

    private static func refusal(_ answer: JSONValue) -> String {
        "\(answer["error"]?["stage"]?.string ?? "") \(answer["error"]?["kind"]?.string ?? "")"
    }
}
