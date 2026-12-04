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
import DeckitWire
import DeckitSystem
@testable import DeckitShell

// The keys of mod `a`'s page on a desktop over a stage that records what it is laid, taken, recorded and set as the
// page asks through the passage, each key pressed as the app gets it.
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

    private let identity = Identity()
    private let passage: Passage
    private let page = ModPage()
    private let desktop: Desktop
    private let sut: Keys

    // MARK: - Initializer
    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "keys-tests-\(UUID().uuidString)")
        passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: ["deckit.app-keys"]))
        desktop = Desktop(
            stage: RecordingStage(),
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        sut = Keys(desktop: desktop, machine: RecordingMachine(), state: KeptState(folder: "shell")) { [page] one in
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
        let content = Content()
        let host = HostWindow(size: CGSize(width: 200, height: 100), title: "", activates: false)
        host.window.contentView?.addSubview(content.view)
        desktop.openFloating(1, mod: "a", name: "f", size: Size(width: 200, height: 100), activates: true)
        desktop.setContent(1, content)
        desktop.press(1)
        host.window.makeFirstResponder(content.view)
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

    // What the page is answered as it takes the chord `code` under `id` in `scope`.
    private func take(_ id: Int, code: String, meta: Bool = false, scope: String = "app") async -> JSONValue {
        let keystroke: JSONValue = .object(["code": .string(code), "meta": .bool(meta)])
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

    // A key down of `code` holding `modifiers`, in `window` or in none.
    private func key(_ code: String, _ modifiers: NSEvent.ModifierFlags = [], in window: NSWindow? = nil) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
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
