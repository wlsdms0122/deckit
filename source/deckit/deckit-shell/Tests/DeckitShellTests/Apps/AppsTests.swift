//
//  AppsTests.swift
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

// The apps as a mod's page with deckit.mods asks for them, over the shell's channels in the passage, of deckit as
// `RecordingCatalog` stands it in and of the desktop's windows: what the conformance cases of the apps do not say.
@Suite("Apps")
@MainActor
struct AppsTests {
    // MARK: - Property
    private let identity = Identity()
    private let passage: Passage
    private let desktop: Desktop
    private let deckit = RecordingCatalog()
    private let page = ModPage()
    private let other = ModPage()
    private let sut: Apps

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "apps-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        sut = Apps(desktop: desktop)
        try sut.bind(passage.layerChannels)
        for (one, mod) in [(page, "switcher"), (other, "mods")] {
            one.listener = passage
            identity.add(one, mod: PageMod(id: mod, granted: ["deckit.mods"]))
        }
        deckit.ids = ["a", "b", "c", "switcher"]
        deckit.fields = ["switcher": ["activationPolicy": .string("accessory")]]
    }

    // MARK: - Test
    @Test("a bundle that does not load is no app: not listed, and refused at call, INVALID_ARGUMENT, opened or quit")
    func broken() async {
        // Given
        deckit.broken = ["b"]
        sut.serve(deckit)

        // When
        let listed = await page.ask(Channels.ShellApps.list.name)
        let opened = await page.ask(Channels.ShellApps.open.name, .object(["id": .string("b")]))
        let quit = await page.ask(Channels.ShellApps.quit.name, .object(["id": .string("b")]))

        // Then
        #expect(
            Self.ids(listed) == ["a", "c"]
                && [opened, quit].map(Self.refusal) == ["call INVALID_ARGUMENT", "call INVALID_ARGUMENT"]
                && deckit.launched.isEmpty && deckit.quit.isEmpty,
            "a bundle that does not load is no app: not listed, and refused at call, INVALID_ARGUMENT, opened or quit"
        )
    }

    @Test("an app whose launch deckit refuses is refused as its launch is")
    func launchRefused() async {
        // Given
        deckit.refusal = CallError("no main.js", kind: "NOT_LOADABLE", stage: "launch")
        sut.serve(deckit)

        // When
        let opened = await page.ask(Channels.ShellApps.open.name, .object(["id": .string("a")]))

        // Then
        #expect(Self.refusal(opened) == "launch NOT_LOADABLE", "an app whose launch deckit refuses is refused so")
    }

    @Test("an app a page that is no web page opens, its overlay window put away, opens its window as the key window")
    func openedAfterOverlay() async {
        // Given
        sut.serve(deckit)
        open(1, mod: "c")
        desktop.input("switcher")
        desktop.openFloating(9, mod: "switcher", name: "main", size: Size(width: 400, height: 300), activates: true)
        desktop.close(9)

        // When
        _ = await page.ask(Channels.ShellApps.open.name, .object(["id": .string("a")]))
        open(2, mod: "a")

        // Then
        #expect(
            desktop.isKey(2) && !desktop.isKey(1),
            "an app a page that is no web page opens, its overlay window put away, opens its window as the key window"
        )
    }

    @Test("the apps open leave out a mod that is no app, though its window is open")
    func recentApps() async {
        // Given
        sut.serve(deckit)
        open(1, mod: "switcher")
        open(2, mod: "a")

        // When
        let recent = await page.ask(Channels.ShellApps.recent.name)

        // Then
        #expect(recent == .object(["value": .array([.string("a")])]), "the apps open leave out a mod that is no app")
    }

    @Test("no page is told while none watches")
    func noneWatches() async {
        // Given
        sut.serve(deckit)
        _ = await page.ask(Channels.ShellApps.list.name)

        // When
        open(1, mod: "a")
        deckit.change()
        await settle()

        // Then
        #expect(page.told.isEmpty, "no page is told while none watches")
    }

    @Test("a page that watches is not told of a change of nothing the list or the recent apps answer, as a run")
    func nothingChanged() async {
        // Given
        sut.serve(deckit)
        _ = await page.ask(Channels.ShellApps.watch.name)

        // When
        deckit.change()
        await settle()

        // Then
        #expect(page.told.isEmpty, "a page that watches is not told of a change of nothing the apps answer")
    }

    @Test("a page that watches, twice, is told once of an app that opens, with nothing said of it")
    func toldOnce() async {
        // Given
        sut.serve(deckit)
        _ = await page.ask(Channels.ShellApps.watch.name)
        _ = await page.ask(Channels.ShellApps.watch.name)

        // When
        open(1, mod: "b")
        deckit.change()
        await settle()

        // Then
        #expect(Self.heard(page) == [.object([:])], "a page that watches, twice, is told once of an app that opens")
    }

    @Test("each page that watches is told of an app that asks for attention")
    func attention() async {
        // Given
        sut.serve(deckit)
        _ = await page.ask(Channels.ShellApps.watch.name)
        _ = await other.ask(Channels.ShellApps.watch.name)
        desktop.input("a")
        open(1, mod: "a")
        await settle()

        // When
        desktop.request(from: "c", to: "b")
        open(2, mod: "b")
        await settle()
        let listed = await page.ask(Channels.ShellApps.list.name)

        // Then
        #expect(
            Self.heard(page).count == 2 && Self.heard(other).count == 2
                && Self.member(listed, "b", "attention") == .bool(true),
            "each page that watches is told of an app that asks for attention"
        )
    }

    @Test("a page is told of an app's icon that changed, and not of a mod that is no app opening a window")
    func iconChanged() async {
        // Given
        sut.serve(deckit)
        _ = await page.ask(Channels.ShellApps.watch.name)

        // When
        deckit.icons["c"] = "<svg viewBox=\"0 0 3 3\"/>"
        deckit.change()
        await settle()
        open(1, mod: "switcher")
        await settle()

        // Then
        #expect(Self.heard(page).count == 1, "a page is told of an app's icon that changed, not of a no app's window")
    }

    @Test("a page is told of the recent apps in another order")
    func reordered() async {
        // Given
        sut.serve(deckit)
        _ = await page.ask(Channels.ShellApps.watch.name)
        open(1, mod: "a")
        open(2, mod: "b")
        desktop.press(2)
        await settle()
        let before = Self.heard(page).count

        // When
        desktop.press(1)
        await settle()

        // Then
        #expect(Self.heard(page).count == before + 1, "a page is told of the recent apps in another order")
    }

    @Test("a page whose end came is told no more, and the others are")
    func ended() async {
        // Given
        sut.serve(deckit)
        _ = await page.ask(Channels.ShellApps.watch.name)
        _ = await other.ask(Channels.ShellApps.watch.name)
        passage.page(page, ended: .replaced)

        // When
        open(1, mod: "a")
        await settle()

        // Then
        #expect(
            Self.heard(page).isEmpty && Self.heard(other).count == 1,
            "a page whose end came is told no more, and the others are"
        )
    }

    // MARK: - Private
    private func open(_ id: Int, mod: String) {
        desktop.open(
            id,
            mod: mod,
            name: "main",
            page: nil,
            size: Size(width: 720, height: 480),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "",
            activates: true
        )
    }

    // The apps' reads and the pages told run as tasks of the main actor: each runs to its end before this does.
    private func settle() async {
        for _ in 0 ..< 20 { await Task.yield() }
    }

    // What `page` was told on the channel `changed`.
    private static func heard(_ page: ModPage) -> [JSONValue] {
        page.told.filter { told in told["channel"]?.string == Channels.ShellApps.changed.name }
            .compactMap { told in told["payload"] }
    }

    private static func ids(_ answer: JSONValue) -> [String] {
        guard case let .array(apps) = answer["value"] else { return [] }

        return apps.compactMap { app in app["id"]?.string }
    }

    private static func member(_ answer: JSONValue, _ id: String, _ name: String) -> JSONValue? {
        guard case let .array(apps) = answer["value"] else { return nil }

        return apps.first { app in app["id"]?.string == id }?[name]
    }

    private static func refusal(_ answer: JSONValue) -> String {
        "\(answer["error"]?["stage"]?.string ?? "") \(answer["error"]?["kind"]?.string ?? "")"
    }
}
