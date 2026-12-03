//
//  PassageTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
@testable import DeckitSystem

// The channels between main and a page, main's side: what a page sends held to the envelope, the channel's guard by
// the mod the page runs and its fields, answers and refusals crossing with their kind. Pages `a` and `b` run mods,
// `a` granted `deckit.test-asks`; `c` runs none.
@MainActor
@Suite("Passage")
struct PassageTests {
    // MARK: - Property
    private let identity = Identity()
    private let sut: Passage
    private let a = FakePage()
    private let b = FakePage()
    private let c = FakePage()

    // MARK: - Initializer
    init() {
        let folder = FileManager.default.temporaryDirectory.appending(path: "passage-tests-\(UUID().uuidString)")
        let identity = identity
        sut = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        identity.add(a, mod: PageMod(id: "a", granted: ["deckit.test-asks"]))
        identity.add(b, mod: PageMod(id: "b", granted: []))
        identity.add(c, name: "c")
        for page in [a, b, c] { page.listener = sut }
        sut.declare([Self.ask, Self.askSync, Self.anyPage, Self.granted, Self.picked, Self.busy, Self.tellMain])
        sut.declare([Self.escape, Self.told])
        sut.answer(Self.ask) { payload, page in
            .string("\(identity.mod(of: page)?.id ?? "") \(payload["a"]?.text ?? "")")
        }
        sut.answer(Self.askSync) { _, page in .string(identity.mod(of: page)?.id ?? "") }
        sut.answer(Self.anyPage) { _, page in .string(identity.name(of: page) ?? identity.mod(of: page)?.id ?? "") }
        sut.answer(Self.granted) { _, page in .string(identity.mod(of: page)?.id ?? "") }
        sut.answer(Self.picked) { _, page in .string(identity.mod(of: page)?.id ?? "") }
        sut.answer(Self.busy) { _, _ in throw CallError("not now", kind: "BUSY") }
    }

    // MARK: - Test
    @Test("a page asks main, sync and not, and a payload not of the channel's fields is refused")
    func aPageAsks() async {
        // Given
        // When
        let asked = await a.ask("test:ask", .object(["a": .string("hi")]))
        let sync = await a.ask("test:ask-sync", sync: true)
        let unfit = await a.ask("test:ask", .object(["a": .number(1)]))
        let extra = await a.ask("test:ask", .object(["a": .string("hi"), "b": .string("no")]))

        // Then
        #expect(asked == .object(["value": .string("a hi")]))
        #expect(sync == .object(["value": .string("a")]))
        #expect(kind(unfit) == "REFUSED")
        #expect(kind(extra) == "REFUSED")
    }

    @Test("a channel is asked sync only as it is declared")
    func syncAsDeclared() async {
        // Given
        // When
        let notSync = await a.ask("test:ask", .object(["a": .string("hi")]), sync: true)
        let otherwise = await a.ask("test:ask-sync")

        // Then
        #expect(kind(notSync) == "REFUSED")
        #expect(kind(otherwise) == "REFUSED")
    }

    @Test("main holds each call to its channel's guard, after the payload is an object and before its fields")
    func guards() async {
        // Given
        // When
        let anyPage = await c.ask("test:any")
        let modByNone = await c.ask("test:ask", .object(["a": .string("hi")]))
        let modByMod = await b.ask("test:ask", .object(["a": .string("hi")]))
        let grantedByNone = await c.ask("test:granted")
        let notGranted = await b.ask("test:granted")
        let isGranted = await a.ask("test:granted")
        let beforeFields = await b.ask("test:granted", .object(["x": .number(1)]))
        let pickedHeld = await b.ask("test:picked", .object(["which": .string("held")]))
        let pickedNone = await b.ask("test:picked", .object(["which": .string("free")]))
        let pickedByNone = await c.ask("test:picked", .object(["which": .string("free")]))
        let pickedWrong = await b.ask("test:picked", .object(["which": .number(1)]))
        let notObject = await a.listener?.page(
            a,
            asked: .object(["channel": .string("test:granted"), "payload": .array([])]),
            sync: false
        )

        // Then
        #expect(anyPage == .object(["value": .string("c")]))
        #expect(kind(modByNone) == "REFUSED")
        #expect(modByMod == .object(["value": .string("b hi")]))
        #expect(kind(grantedByNone) == "REFUSED")
        #expect(kind(notGranted) == "NOT_PERMITTED")
        #expect(isGranted == .object(["value": .string("a")]))
        #expect(kind(beforeFields) == "NOT_PERMITTED")
        #expect(kind(pickedHeld) == "NOT_PERMITTED")
        #expect(pickedNone == .object(["value": .string("b")]))
        #expect(kind(pickedByNone) == "REFUSED")
        #expect(kind(pickedWrong) == "REFUSED")
        #expect(kind(notObject ?? .null) == "REFUSED")
    }

    @Test("an error crosses with its kind, and a channel nothing answers is refused")
    func errorsCross() async {
        // Given
        // When
        let busy = await a.ask("test:busy")
        let unanswered = await a.ask("test:none")

        // Then
        #expect(kind(busy) == "BUSY")
        #expect(message(busy) == "not now")
        #expect(message(unanswered) == "test:none is not answered")
    }

    @Test("main hears what a page tells, and only what fits")
    func mainHears() {
        // Given
        var heard: [String] = []
        sut.hear(Self.tellMain) { payload, page in
            heard.append("\(identity.mod(of: page)?.id ?? "") \(payload["state"]?.text ?? "")")
        }

        // When
        a.tell("test:tell", .object(["state": .string("told")]))
        a.tell("test:tell", .object(["state": .number(1)]))
        c.tell("test:tell", .object(["state": .string("by none")]))
        a.tell("test:unheard")

        // Then
        #expect(heard == ["a told"])
    }

    @Test("a page's answer counts only from the page asked, and its error crosses with its kind")
    func pagesAnswer() async throws {
        // Given
        a.heard = { [b] page, question in
            b.answer(question, with: ["value": .string("B's")])
            page.answer(question, with: ["value": .string("A took Escape")])
        }

        // When
        let answered = try await sut.ask(a, on: Self.escape)
        b.heard = { page, question in
            page.answer(question, with: ["error": .object(["message": .string("not now"), "kind": .string("BUSY")])])
        }
        let refused = await thrown { try await sut.ask(b, on: Self.escape) }

        // Then
        #expect(answered == .string("A took Escape"))
        #expect(refused == CallError("not now", kind: "BUSY"))
    }

    @Test("a question main gave up on is dropped, and a page gone or destroyed refuses what it was asked")
    func questionsEnd() async throws {
        // Given
        var questions: [JSONValue] = []
        a.heard = { _, question in questions.append(question) }

        // When
        let timedOut = await thrown { try await sut.ask(a, on: Self.escape, timeout: 0.05) }
        if let late = questions.first { a.answer(late, with: ["value": .string("late")]) }
        let crashing = Task { [sut, a] in await thrown { try await sut.ask(a, on: Self.escape) } }
        try await Task.sleep(for: .milliseconds(20))
        sut.page(a, ended: .gone("oom"))
        let crashed = await crashing.value
        b.close()
        let destroyed = await thrown { try await sut.ask(b, on: Self.escape) }

        // Then
        #expect(timedOut?.message == "test:escape: no answer")
        #expect(crashed?.message == "test:escape: the page is gone")
        #expect(destroyed?.message == "test:escape: the page is gone")
    }

    @Test("a layer binds its own channels beside deckit's, never one deckit declared, used yet or not")
    func layerChannels() async throws {
        // Given
        let layer = sut.layerChannels
        try layer.answer(Self.said) { _, page in .string(identity.mod(of: page)?.id ?? "") }

        // When
        let answered = await a.ask("test:said")
        let answer = Result { try layer.answer(Self.ask) { _, _ in .null } }
        let heard = Result { try layer.hear(Self.tellMain) { _, _ in } }
        let hear = Result { try layer.hear(Self.heard) { _, _ in } }
        let tell = Result { try layer.tell(a, on: Self.told) }

        // Then
        #expect(answered == .object(["value": .string("a")]))
        #expect(throws: LayerChannelError.deckits("test:ask")) { try answer.get() }
        #expect(throws: LayerChannelError.deckits("test:tell")) { try heard.get() }
        #expect(throws: Never.self) { try hear.get() }
        #expect(throws: LayerChannelError.deckits("test:told")) { try tell.get() }
    }

    // MARK: - Private
    private static let said = Channel(
        name: "test:said", to: .main, fields: [], reply: true, sync: false, guard: .modPage
    )
    private static let heard = Channel(
        name: "test:heard", to: .main, fields: [], reply: false, sync: false, guard: .modPage
    )
    private static let told = Channel(
        name: "test:told", to: .page, fields: [], reply: false, sync: false, guard: nil
    )
    private static let ask = Channel(
        name: "test:ask", to: .main, fields: [Field("a", .string)], reply: true, sync: false, guard: .modPage
    )
    private static let askSync = Channel(
        name: "test:ask-sync", to: .main, fields: [], reply: true, sync: true, guard: .modPage
    )
    private static let anyPage = Channel(
        name: "test:any", to: .main, fields: [], reply: true, sync: false, guard: .anyPage
    )
    private static let granted = Channel(
        name: "test:granted", to: .main, fields: [], reply: true, sync: false, guard: .permission("deckit.test-asks")
    )
    private static let picked = Channel(
        name: "test:picked",
        to: .main,
        fields: [Field("which", .string)],
        reply: true,
        sync: false,
        guard: .picker(Picker(field: "which", by: ["held": "deckit.test-asks"], otherwise: nil))
    )
    private static let busy = Channel(
        name: "test:busy", to: .main, fields: [], reply: true, sync: false, guard: .modPage
    )
    private static let tellMain = Channel(
        name: "test:tell", to: .main, fields: [Field("state", .string)], reply: false, sync: false, guard: .modPage
    )
    private static let escape = Channel(
        name: "test:escape", to: .page, fields: [], reply: true, sync: false, guard: nil
    )

    private func kind(_ answer: JSONValue) -> String? {
        guard case let .object(members) = answer, case let .object(error)? = members["error"],
            case let .string(kind)? = error["kind"]
        else {
            return nil
        }

        return kind
    }

    private func message(_ answer: JSONValue) -> String? {
        guard case let .object(members) = answer, case let .object(error)? = members["error"],
            case let .string(message)? = error["message"]
        else {
            return nil
        }

        return message
    }

    private func thrown(_ call: () async throws -> JSONValue) async -> CallError? {
        do {
            _ = try await call()
            return nil
        } catch {
            return error as? CallError
        }
    }
}
