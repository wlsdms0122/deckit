//
//  KeysTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import Testing
import Deck
import Deckit
import DeckitWire
import DeckitSystem
@testable import DeckitShell

// The keys of mod `a`'s page, granted deckit.app-keys and deckit.shell-keys, on a desktop over a stage that records
// what it is laid, taken, recorded and set as the page asks through the passage, each key pressed as the app gets it.
// The shell's state is read where a test keeps a chord. Beside the conformance cases, from cli/test/key.js's checks.
@Suite("Keys")
@MainActor
struct KeysTests {
    // MARK: - Property
    // A window's content that takes the keyboard.
    final class Content: StagePage {
        let view: NSView = Field()
        var inputRegion: [CGRect]?
        var isClosed = false
    }

    final class Field: NSView {
        override var acceptsFirstResponder: Bool { true }
    }

    private let home = FileManager.default.temporaryDirectory.appending(path: "keys-tests-\(UUID().uuidString)")
    private let identity = Identity()
    private let state = KeptState(folder: "shell")
    private let passage: Passage
    private let page = ModPage()
    private let desktop: Desktop
    private let sut: Keys

    // MARK: - Initializer
    init() throws {
        passage = Passage(identity: identity, log: Log(folder: home, name: "test"))
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: ["deckit.app-keys", "deckit.shell-keys"]))
        desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        sut = Keys(desktop: desktop, machine: RecordingMachine(), state: state) { [page] one in
            one === page ? "a" : nil
        }
        try sut.bind(passage.layerChannels)
    }

    // MARK: - Test
    @Test("a chord told to a mod is input of that mod, which may activate")
    func chordInput() async {
        // Given
        open(1, mod: "a")
        open(2, mod: "b")
        desktop.press(2)
        _ = await take(1, code: "KeyK", meta: true)
        // When
        let taken = sut.pressed(key("KeyK", [.command]))
        desktop.orderFront(1)
        // Then
        #expect(
            taken && desktop.windowsNow().map { "\($0.id) \($0.key)" } == ["2 false", "1 true"],
            "a chord told to a mod is input of that mod, which may activate"
        )
    }

    @Test("a key pressed in an overlay window's content is handed to the recording of its mod")
    func recordsOverlay() {
        // Given
        let host = overlay()
        say(Channels.ShellKey.record, .object(["id": .number(3)]))
        // When
        let taken = sut.pressed(key("KeyJ", [.command], in: host.window))
        // Then
        #expect(
            taken && told(Channels.ShellKey.recorded) == [.object([
                "id": .number(3),
                "keystroke": .object([
                    "code": .string("KeyJ"), "meta": .bool(true), "control": .bool(false), "alt": .bool(false),
                    "shift": .bool(false)
                ])
            ])],
            "a key pressed in an overlay window's content is handed to the recording of its mod"
        )
    }

    @Test(
        "a press is told numbered, released as the keyboard holds none of its chord's modifiers, at once for none"
    )
    func pressAndRelease() async {
        // Given
        _ = await take(3, code: "Tab", control: true, shift: true)
        _ = await take(4, code: "F5")
        _ = sut.pressed(key("Tab", [.control, .shift]))
        // When
        sut.heard(key("ShiftLeft", [.control, .shift], type: .keyUp), in: nil)
        sut.heard(key("Tab", [.control], type: .keyUp), in: nil)
        let stillHeld = told(Channels.ShellKey.released)
        sut.heard(key("ControlLeft", [.control], type: .keyUp), in: nil)
        let letGo = told(Channels.ShellKey.released)
        _ = sut.pressed(key("F5"))
        // Then
        #expect(
            told(Channels.ShellKey.pressed) == [press(1, id: 3), press(2, id: 4)]
                && stillHeld.isEmpty
                && letGo == [press(1)]
                && told(Channels.ShellKey.released) == [press(1), press(2)],
            "a press is told numbered, released as the keyboard holds none of its chord's modifiers, at once for none"
        )
    }

    @Test("a change of the modifiers releases a press as its modifier's key goes up, not as it goes down")
    func modifierChange() async {
        // Given
        _ = await take(3, code: "Tab", alt: true)
        _ = sut.pressed(key("Tab", [.option]))
        // When
        sut.heard(key("AltRight", [.option], type: .flagsChanged), in: nil)
        let stillHeld = told(Channels.ShellKey.released)
        sut.heard(key("AltLeft", [], type: .flagsChanged), in: nil)
        // Then
        #expect(
            stillHeld.isEmpty && told(Channels.ShellKey.released) == [press(1)],
            "a change of the modifiers releases a press as its modifier's key goes up, not as it goes down"
        )
    }

    @Test("a chord let go while held is told no release")
    func letGoWhileHeld() async {
        // Given
        _ = await take(3, code: "Tab", control: true, shift: true)
        _ = sut.pressed(key("Tab", [.control, .shift]))
        say(Channels.ShellKey.release, .object(["id": .number(3)]))
        // When
        sut.heard(key("ControlLeft", [], type: .keyUp), in: nil)
        // Then
        #expect(told(Channels.ShellKey.released).isEmpty, "a chord let go while held is told no release")
    }

    @Test("a stop of another recording stops nothing")
    func stopOfAnother() {
        // Given
        let host = overlay()
        say(Channels.ShellKey.record, .object(["id": .number(1)]))
        say(Channels.ShellKey.stopRecording, .object(["id": .number(2)]))
        // When
        let taken = sut.pressed(key("KeyR", in: host.window))
        // Then
        #expect(
            taken && told(Channels.ShellKey.recorded).count == 1,
            "a stop of another recording stops nothing"
        )
    }

    @Test("a key set to a keystroke of no code is refused INVALID_ARGUMENT")
    func setOfNoCode() async {
        // Given
        let payload: JSONValue = .object(["id": .string("closeWindow"), "keystroke": .object(["meta": .bool(true)])])
        // When
        let answer = await page.ask(Channels.ShellKey.set.name, payload)
        // Then
        #expect(
            answer["error"]?["kind"]?.string == "INVALID_ARGUMENT",
            "a key set to a keystroke of no code is refused INVALID_ARGUMENT"
        )
    }

    @Test("a key set is kept in the shell's state, and one reset keeps no chord there", .timeLimit(.minutes(1)))
    func keptAndReset() async throws {
        // Given
        let core = Core()
        _ = try await core.initialize(
            home: home,
            ship: [],
            sources: [],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        try await state.load(from: core, log: Log(folder: home, name: "test"))
        let keystroke: JSONValue = .object(["code": .string("KeyJ"), "meta": .bool(true)])
        _ = await page.ask(
            Channels.ShellKey.set.name,
            .object(["id": .string("closeWindow"), "keystroke": keystroke])
        )
        let set = state.read("keys")?["closeWindow"]?["code"]
        // When
        _ = await page.ask(Channels.ShellKey.reset.name, .object(["id": .string("closeWindow")]))
        // Then
        #expect(
            set == .string("KeyJ") && state.read("keys") == .object([:]),
            "a key set is kept in the shell's state, and one reset keeps no chord there"
        )
    }

    @Test(
        "any page releases a chord, records and stops recording; a mod's page asks whether the app is in front"
    )
    func guards() {
        // Given
        let channels = [Channels.ShellKey.release, Channels.ShellKey.record, Channels.ShellKey.stopRecording]
        // When, then
        #expect(
            channels.allSatisfy { one in one.guard == .anyPage } && Channels.ShellKey.active.guard == .modPage,
            "any page releases a chord, records and stops recording; a mod's page asks whether the app is in front"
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

    // A window over an overlay window of mod `a`, pressed, whose content is first responder: its keys are pressed in
    // mod `a`'s page.
    private func overlay() -> HostWindow {
        let content = Content()
        let host = HostWindow(kind: .titled, size: CGSize(width: 200, height: 100), title: "", activates: false)
        host.window.contentView?.addSubview(content.view)
        desktop.openFloating(1, mod: "a", name: "f", size: Size(width: 200, height: 100), activates: true)
        desktop.setContent(1, content)
        desktop.press(1)
        host.window.makeFirstResponder(content.view)
        return host
    }

    // What the page is answered as it takes the chord `code` under `id` in `scope`.
    private func take(
        _ id: Int,
        code: String,
        meta: Bool = false,
        control: Bool = false,
        alt: Bool = false,
        shift: Bool = false,
        scope: String = "app"
    ) async -> JSONValue {
        let keystroke: JSONValue = .object([
            "code": .string(code), "meta": .bool(meta), "control": .bool(control), "alt": .bool(alt),
            "shift": .bool(shift)
        ])
        let payload: JSONValue = .object(["id": .number(Double(id)), "keystroke": keystroke, "scope": .string(scope)])
        return await page.ask(Channels.ShellKey.take.name, payload)
    }

    private func say(_ channel: Channel, _ payload: JSONValue) {
        passage.page(page, told: .object(["channel": .string(channel.name), "payload": payload]))
    }

    // The payloads the page was told on `channel`.
    private func told(_ channel: Channel) -> [JSONValue] {
        page.told.compactMap { one in
            one["channel"]?.string == channel.name ? one["payload"] ?? .null : nil
        }
    }

    // A press told to the page, of the chord taken under `id`, or its release where `id` is nil.
    private func press(_ press: Int, id: Int? = nil) -> JSONValue {
        guard let id else { return .object(["press": .number(Double(press))]) }
        return .object(["id": .number(Double(id)), "press": .number(Double(press))])
    }

    // A key event of `type` at `code` holding `modifiers`, in `window` or in none.
    private func key(
        _ code: String,
        _ modifiers: NSEvent.ModifierFlags = [],
        type: NSEvent.EventType = .keyDown,
        in window: NSWindow? = nil
    ) -> NSEvent {
        NSEvent.keyEvent(
            with: type,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: 0,
            windowNumber: window?.windowNumber ?? 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: KeyCode(name: code)?.value ?? 0
        )!
    }
}
