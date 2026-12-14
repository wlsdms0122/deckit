//
//  AttachTests.swift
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

// What the shell hands deckit as a host app connects: its manifest fields, its permissions and its layer, which tells
// each mod's page the shell is attached.
@Suite("Attach")
@MainActor
struct AttachTests {
    // MARK: - Property
    // A window's content that takes the keyboard.
    final class Page: StagePage {
        let view: NSView = Field()
        var inputRegion: [CGRect]?
        var isClosed = false
    }

    final class Field: NSView {
        override var acceptsFirstResponder: Bool { true }
    }

    // MARK: - Test
    @Test("a key into the key window's content is input of its mod, one where no window is key input of none")
    func keyInput() throws {
        // Given
        let stage = Stage()
        let host = HostWindow(kind: .titled, size: CGSize(width: 1280, height: 800), title: "", activates: false)
        stage.place(in: host)
        let attach = Attach(
            folders: RecordingMachine(),
            reveal: RecordingMachine(),
            floating: RecordingMachine(),
            keys: RecordingMachine(),
            stage: stage
        )
        let desktop = attach.desktop
        open(1, mod: "mod-a", on: desktop)
        desktop.setContent(1, Page())
        desktop.press(1)
        desktop.request(from: "mod-a", to: "mod-b")
        let key = {
            let event = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: host.window.windowNumber, context: nil, characters: "a",
                charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0x00
            )
            _ = event.map(attach.input.took)
        }
        let seen = { desktop.windowsNow().map { "\($0.id) \($0.key)" } }
        // When
        key()
        open(2, mod: "mod-b", on: desktop)
        let typed = seen()
        desktop.close(2)
        desktop.minimize(1)
        key()
        desktop.orderFront(1)
        // Then
        #expect(typed == ["2 false", "1 true"], "a key into main is mod-a's input, which ends what the request handed")
        #expect(seen() == ["1 false"], "a key where no window is key is input of none: main comes in front, not key")
    }

    @Test("a press and a let go of the mouse in a window go on to the window, the shell's keys hearing none")
    func pointerPassed() throws {
        // Given
        let stage = Stage()
        let host = HostWindow(kind: .titled, size: CGSize(width: 1280, height: 800), title: "", activates: false)
        stage.place(in: host)
        let sut = Attach(
            folders: RecordingMachine(),
            reveal: RecordingMachine(),
            floating: RecordingMachine(),
            keys: RecordingMachine(),
            stage: stage
        )
        let events = [NSEvent.EventType.leftMouseDown, .leftMouseUp].compactMap { type in
            NSEvent.mouseEvent(
                with: type,
                location: CGPoint(x: 40, y: 40),
                modifierFlags: [],
                timestamp: 0,
                windowNumber: host.window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            )
        }

        // When
        let took = events.map(sut.input.took)

        // Then
        #expect(took == [false, false], "the shell takes no press of the mouse: it goes on to the window")
    }

    @Test("the shell reads the fields of the desktop, the view, the icon, the keywords, then the styles")
    func fields() {
        // Given
        // When
        let fields = Attach.fields

        // Then
        #expect(
            fields == ["activationPolicy", "view", "icon", "keywords", "styles"],
            "the shell reads the fields of the desktop, the view, the icon, the keywords, then the styles"
        )
    }

    @Test("the shell defines the windows', keys', look's, seats' then spaces' permissions, the system's privileged")
    func permissions() {
        // Given
        // When
        let permissions = Attach.permissions

        // Then
        #expect(
            permissions.map(\.id) == [
                "system.overlay-windows", "deckit.panel-windows", "deckit.app-keys", "system.global-keys",
                "deckit.shell-keys", "deckit.styles", "deckit.fonts", "deckit.seats", "deckit.spaces"
            ] && permissions.filter(\.privileged).map(\.id) == ["deckit.shell-keys", "deckit.seats", "deckit.spaces"]
                && permissions.allSatisfy { !$0.name.isEmpty && !$0.description.isEmpty },
            Comment(rawValue: "the shell defines the windows', keys', look's, seats' then spaces' permissions, "
                + "the system's privileged")
        )
    }

    @Test("a mod's page is told the shell is attached, over the layers stacked before it, handed nothing")
    func toldAttached() async {
        // Given
        let identity = Identity()
        let folder = FileManager.default.temporaryDirectory.appending(path: "attach-tests-\(UUID().uuidString)")
        let passage = Passage(identity: identity, log: Log(folder: folder, name: "test"))
        let setup = Setup(passage: passage, identity: identity)
        let page = ModPage()
        page.listener = passage
        identity.add(page, mod: PageMod(id: "a", granted: []))
        setup.stack(Layer(name: "web"))

        // When
        setup.stack(Attach(
            folders: RecordingMachine(),
            reveal: RecordingMachine(),
            floating: RecordingMachine(),
            keys: RecordingMachine(),
            stage: Stage()
        ).layer)
        let answer = await page.ask(Channels.DeckitSetup.setup.name, sync: true)

        // Then
        #expect(
            answer == .object(["value": .object(["layers": .array([
                .object(["name": .string("web"), "setup": .null]),
                .object(["name": .string("shell"), "setup": .null])
            ])])]),
            "a mod's page is told the shell is attached, over the layers stacked before it, handed nothing"
        )
    }

    // MARK: - Private
    private func open(_ id: Int, mod: String, on desktop: Desktop) {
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
}
