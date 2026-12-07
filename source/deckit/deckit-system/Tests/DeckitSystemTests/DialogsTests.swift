//
//  DialogsTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deck
import Deckit
import DeckitSystem

@MainActor
@Suite(.serialized)
final class DialogsTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "dialogs-tests-\(UUID().uuidString)")
    private let core = Core()
    private let identity = Identity()
    private let machine = FakeDialogs()
    private let sut: Dialogs
    // What shows the dialogs was told, as `asked <ask> <kind> <from> <message> <value>` and `withdrawn <ask>`.
    private var told: [String] = []
    private var answers: DialogAnswers?
    // The page -> the mod whose page it is, and whether it is a web page.
    private var owners: [ObjectIdentifier: PageOwner] = [:]

    init() {
        sut = Dialogs(core: core, identity: identity, machine: machine)
    }

    // MARK: - Test
    @Test("a window's dialog is asked from its mod's name and replied the first answer, the refusal for one of no kind")
    func answered() async throws {
        // Given
        try await started()
        let page = owned(by: "notes", web: false)

        // When
        let confirm = Task { await machine.ask(page, PageDialog(kind: "confirm", message: "Sure?", origin: "x")) }
        try await until { told.count == 1 }
        answers?.answer(1, .bool(true))
        answers?.answer(1, .bool(false))
        let confirmed = await confirm.value
        let prompt = Task {
            await machine.ask(page, PageDialog(kind: "prompt", message: "Name?", value: "a", origin: "x"))
        }
        try await until { told.count == 3 }
        answers?.answer(2, .number(1))
        let prompted = await prompt.value

        // Then
        #expect(confirmed == .bool(true))
        #expect(prompted == nil)
        #expect(told == ["asked 1 confirm Notes Sure? ", "withdrawn 1", "asked 2 prompt Notes Name? a", "withdrawn 2"])
        #expect(machine.watching == 0)
    }

    @Test("a web page's dialog is asked from the site's origin, and refused as its page ends")
    func withdrawnAsThePageEnds() async throws {
        // Given
        try await started()
        let page = owned(by: "notes", web: true)

        // When
        let leave = Task { await machine.ask(page, PageDialog(kind: "leave", message: "", origin: "https://a.test")) }
        try await until { told.count == 1 }
        machine.end(page)
        let left = await leave.value
        answers?.answer(1, .bool(true))

        // Then
        #expect(left == nil)
        #expect(told == ["asked 1 leave https://a.test  ", "withdrawn 1"])
    }

    @Test("a dialog is refused at once unserved, of a mod's own page, a named page, a page of no mod, or a second")
    func refused() async throws {
        // Given
        try await started(serve: false)
        let window = owned(by: "notes", web: false)
        let dialog = PageDialog(kind: "alert", message: "Hi", origin: "x")
        let unserved = await machine.ask(window, dialog)
        answers = try sut.serve(whose: whose, asked: asked, withdrawn: withdrawn)
        let own = owned(by: "notes", web: false)
        identity.add(own, mod: PageMod(id: "notes", granted: []))
        let named = owned(by: "notes", web: false)
        identity.add(named, name: "shell")
        let unknown = owned(by: "gone", web: false)

        // When
        let first = Task { await machine.ask(window, dialog) }
        try await until { told.count == 1 }
        let second = await machine.ask(window, dialog)
        let refusals = [
            await machine.ask(own, dialog),
            await machine.ask(named, dialog),
            await machine.ask(unknown, dialog),
            await machine.ask(FakePage(), dialog)
        ]
        answers?.refuse(1)
        let alerted = await first.value

        // Then
        #expect(unserved == nil)
        #expect(second == nil)
        #expect(refusals == [nil, nil, nil, nil])
        #expect(alerted == nil)
        #expect(told == ["asked 1 alert Notes Hi ", "withdrawn 1"])
        var again: (any Error)?
        do {
            _ = try sut.serve(whose: { _ in nil }, asked: { _ in }, withdrawn: { _ in })
        } catch {
            again = error
        }
        #expect(again is CallError)
    }

    // MARK: - Private
    // The core with the mod `notes`, named Notes, read; the dialogs started, and served unless `serve` is false.
    private func started(serve: Bool = true) async throws {
        let folder = root.appending(path: "source/notes")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let manifest = "id = \"notes\"\nname = \"Notes\"\nversion = \"1.0.0\"\napi = \"1.0.0\"\nmain = \"main.js\"\n"
        try Data(manifest.utf8).write(to: folder.appending(path: "manifest.toml"))
        try Data("// notes".utf8).write(to: folder.appending(path: "main.js"))
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [],
            sources: [root.appending(path: "source", directoryHint: .isDirectory)],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        _ = try await core.readCatalog()
        sut.start()
        if serve { answers = try sut.serve(whose: whose, asked: asked, withdrawn: withdrawn) }
    }

    // A page of the mod `mod`'s.
    private func owned(by mod: String, web: Bool) -> FakePage {
        let page = FakePage()
        owners[ObjectIdentifier(page)] = PageOwner(mod: mod, web: web)
        return page
    }

    private func whose(_ page: any Page) -> PageOwner? {
        owners[ObjectIdentifier(page)]
    }

    private func asked(_ dialog: AskedDialog) {
        told.append("asked \(dialog.ask) \(dialog.kind) \(dialog.from) \(dialog.message) \(dialog.value)")
    }

    private func withdrawn(_ ask: Int) {
        told.append("withdrawn \(ask)")
    }

    // Waits until `done` holds, a moment at a time.
    private func until(_ done: () -> Bool) async throws {
        for _ in 0..<200 where !done() { try await Task.sleep(for: .milliseconds(10)) }
        #expect(done())
    }
}
