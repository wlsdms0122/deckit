//
//  FilesTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
import DeckitSystem
@testable import DeckitShell

// The person's files as a mod's page asks for them, over the shell's channels bound in the passage as the shell is
// attached: the folders chosen in the machine's dialog, a path revealed by the machine, and what is refused.
@Suite("Files")
@MainActor
struct FilesTests {
    // MARK: - Property
    private let machine = RecordingMachine()
    private let identity = Identity()
    private let page = ModPage()
    private let passage: Passage

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "files-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        let attach = Attach(folders: machine, reveal: machine, floating: machine, keys: machine, stage: Stage())
        try attach.bind(passage.layerChannels)
        page.listener = passage
    }

    // MARK: - Test
    @Test("the folders chosen are answered, one unless many are asked for, the dialog's button Choose")
    func chooseFolders() async {
        // Given
        identity.add(page, mod: PageMod(id: "a", granted: []))
        machine.chosen = ["/a", "/b"]

        // When
        let one = await page.ask(Channels.ShellFiles.chooseFolders.name, .object([
            "multiple": .bool(false), "title": .string("Add"), "message": .string("Pick")
        ]))
        let many = await page.ask(Channels.ShellFiles.chooseFolders.name, .object(["multiple": .bool(true)]))

        // Then
        #expect(
            one == .object(["value": .array([.string("/a")])])
                && many == .object(["value": .array([.string("/a"), .string("/b")])])
                && machine.asked == ["folders Add Choose Pick false", "folders  Choose  true"],
            "the folders chosen are answered, one unless many are asked for, the dialog's button Choose"
        )
    }

    @Test("none chosen is answered as none")
    func noneChosen() async {
        // Given
        identity.add(page, mod: PageMod(id: "a", granted: []))

        // When
        let answer = await page.ask(Channels.ShellFiles.chooseFolders.name, .object(["multiple": .bool(true)]))

        // Then
        #expect(answer == .object(["value": .array([])]), "none chosen is answered as none")
    }

    @Test("an absolute path is revealed, and one that is not shows nothing, both answered nothing")
    func reveal() async {
        // Given
        identity.add(page, mod: PageMod(id: "a", granted: []))

        // When
        let absolute = await page.ask(Channels.ShellFiles.reveal.name, .object(["path": .string("/a/b.txt")]))
        let relative = await page.ask(Channels.ShellFiles.reveal.name, .object(["path": .string("a/b.txt")]))

        // Then
        #expect(
            absolute == .object(["value": .null]) && relative == .object(["value": .null])
                && machine.asked == ["reveal /a/b.txt"],
            "an absolute path is revealed, and one that is not shows nothing, both answered nothing"
        )
    }

    @Test("a page that runs no mod is refused REFUSED, and the machine is not asked")
    func noMod() async {
        // Given
        identity.add(page, name: "desktop")

        // When
        let folders = await page.ask(Channels.ShellFiles.chooseFolders.name, .object(["multiple": .bool(false)]))
        let reveal = await page.ask(Channels.ShellFiles.reveal.name, .object(["path": .string("/a")]))

        // Then
        #expect(
            [folders, reveal].allSatisfy { kind(of: $0) == "REFUSED" } && machine.asked.isEmpty,
            "a page that runs no mod is refused REFUSED, and the machine is not asked"
        )
    }

    @Test("arguments that are not the channel's fields are refused REFUSED, and the machine is not asked")
    func invalid() async {
        // Given
        identity.add(page, mod: PageMod(id: "a", granted: []))

        // When
        let folders = await page.ask(Channels.ShellFiles.chooseFolders.name, .object(["title": .string("Add")]))
        let titled = await page.ask(Channels.ShellFiles.chooseFolders.name, .object([
            "multiple": .bool(false), "title": .number(1)
        ]))
        let reveal = await page.ask(Channels.ShellFiles.reveal.name, .object(["path": .number(1)]))

        // Then
        #expect(
            [folders, titled, reveal].allSatisfy { kind(of: $0) == "REFUSED" } && machine.asked.isEmpty,
            "arguments that are not the channel's fields are refused REFUSED, and the machine is not asked"
        )
    }

    // MARK: - Private
    private func kind(of answer: JSONValue) -> String? {
        answer["error"]?["kind"]?.string
    }
}
