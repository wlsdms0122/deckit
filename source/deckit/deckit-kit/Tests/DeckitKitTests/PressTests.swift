//
//  PressTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import AppKit
import Deck
import SwiftUI
import Testing
@testable import DeckitKit

// The parts that take a press themselves, a press sent to a window that is not key as a seat's press is: a listbox
// row picked and chosen by it, a menu row chosen as the button goes down at each opening, and a presentation's
// backdrop closing the presentation; and a chord the row's view then takes. The window is ordered in, away from every
// screen, and never made key.
@Suite("Press")
@MainActor
struct PressTests {
    // MARK: - Public
    @Test("a press sent on a listbox row picks it and chooses it, read as selected")
    func listboxRowPicked() throws {
        let picked = PickedKey()
        var chosen: [String] = []
        let surface = HostedSurface(
            DeckitListbox(
                ["One", "Two"],
                key: \.self,
                active: Binding(get: { picked.key }, set: { picked.key = $0 }),
                name: "Spaces",
                label: { $0 },
                choose: { chosen.append($0) }
            ) { _, _ in
                Color.clear.frame(height: 30)
            }
        )
        defer { surface.window.close() }
        surface.window.orderFrontRegardless()
        surface.hosting.layoutSubtreeIfNeeded()

        Self.press(at: CGPoint(x: 40, y: 45), in: surface)

        #expect(picked.key == "Two")
        #expect(chosen == ["Two"])
        let lines = try #require(Self.lines(surface))
        let selected = lines.filter { Self.member($0, "states") == .array([.string("selected")]) }
        #expect(selected.map { Self.member($0, "name") } == [.string("Two")])
    }

    @Test("a key with Command reaches the view a press gave the keyboard, as a plain key does, and is taken")
    func commandKeyTaken() throws {
        let picked = PickedKey()
        var removed: [String] = []
        let surface = HostedSurface(
            DeckitListbox(
                ["One", "Two"],
                key: \.self,
                active: Binding(get: { picked.key }, set: { picked.key = $0 }),
                name: "Rows",
                label: { $0 },
                choosesOnPress: false
            ) { _, _ in
                Color.clear.frame(height: 30)
            }
            .onKeyPress(.delete, phases: .down) { press in
                guard press.modifiers.contains(.command), let key = picked.key else { return .ignored }
                removed.append(key)
                return .handled
            }
        )
        defer { surface.window.close() }
        surface.window.orderFrontRegardless()
        surface.hosting.layoutSubtreeIfNeeded()
        Self.press(at: CGPoint(x: 40, y: 45), in: surface)
        try Self.key(51, "\u{7F}", .command, in: surface)
        try Self.key(126, "\u{F700}", [], in: surface)
        let arrowMissed = surface.window.missed

        surface.window.missed = false
        try Self.key(51, "\u{7F}", .command, in: surface)

        #expect(!arrowMissed && picked.key == "One")
        #expect(removed.last == "One")
        #expect(!surface.window.missed)
    }

    @Test("a key sent to a quick pick's window types in its field with no press first")
    func quickPickTakesKeys() throws {
        let typed = PickedKey()
        let surface = HostedSurface(
            DeckitQuickPick(
                ["Mail", "Notes"],
                key: \.self,
                text: Binding(get: { typed.key ?? "" }, set: { typed.key = $0 }),
                active: .constant(nil),
                placeholder: "Switch to",
                label: { $0 },
                pick: { _ in }
            ) { item, _ in
                DeckitRow(item)
            }
        )
        defer { surface.window.close() }
        surface.window.orderFrontRegardless()
        surface.hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        try Self.key(46, "m", [], in: surface)
        try Self.key(0, "a", [], in: surface)

        #expect(typed.key == "ma")
    }

    @Test("Return on a quick pick picks the active option of the list it shows now, the list changed once shown")
    func quickPickEntersChangedList() throws {
        let list = PickList()
        list.items = ["Mail"]
        list.active = "Mail"
        let surface = HostedSurface(PickListView(list: list))
        defer { surface.window.close() }
        surface.window.orderFrontRegardless()
        surface.hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        try Self.key(0, "a", [], in: surface)
        list.items = ["Answer", "Mail"]
        list.active = "Answer"
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        try Self.key(36, "\r", [], in: surface)

        #expect(list.picked == ["Answer"])
    }

    @Test("a press sent on a presentation's backdrop closes it")
    func backdropCloses() {
        var closes = 0
        let root = Color.white
            .frame(width: 80, height: 20)
            .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                [Presentation(id: UUID(), anchor: anchor, content: AnyView(Text("Menu")), close: { closes += 1 })]
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(PresentationLayer(open: OpenPresentations()))
        let surface = HostedSurface(root)
        defer { surface.window.close() }
        surface.window.orderFrontRegardless()
        surface.hosting.layoutSubtreeIfNeeded()

        Self.press(at: CGPoint(x: 220, y: 80), in: surface)

        #expect(closes == 1)
    }

    @Test("a menu chooses the row the primary button goes down on at each of its openings, with no button up")
    func menuChoosesEachOpening() {
        let flag = OpenFlag()
        var runs = 0
        let root = MenuProbe(flag: flag, items: [MenuItem("Keep") { runs += 1 }])
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(PresentationLayer(open: OpenPresentations()))
        let surface = HostedSurface(root)
        defer { surface.window.close() }
        surface.window.orderFrontRegardless()
        surface.hosting.layoutSubtreeIfNeeded()

        for opening in 1 ... 2 {
            flag.isOpen = true
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            surface.hosting.layoutSubtreeIfNeeded()
            Self.send([.leftMouseDown], at: CGPoint(x: 40, y: 40), in: surface)
            #expect(runs == opening)
            #expect(!flag.isOpen)
        }
    }

    // MARK: - Private
    // A press of the primary button sent down and up at `point`, in the surface's points from its top left.
    private static func press(at point: CGPoint, in surface: HostedSurface) {
        send([.leftMouseDown, .leftMouseUp], at: point, in: surface)
    }

    // The pointer events `types` sent at `point`, in the surface's points from its top left.
    private static func send(_ types: [NSEvent.EventType], at point: CGPoint, in surface: HostedSurface) {
        for type in types {
            guard let event = NSEvent.mouseEvent(
                with: type,
                location: CGPoint(x: point.x, y: surface.hosting.bounds.height - point.y),
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: surface.window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            ) else { continue }
            surface.window.sendEvent(event)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        surface.hosting.layoutSubtreeIfNeeded()
    }

    // A key down of `code` and `characters` held with `modifiers`, made as a seat's key is and sent to the surface's
    // window, the window's miss cleared first.
    private static func key(
        _ code: UInt16,
        _ characters: String,
        _ modifiers: NSEvent.ModifierFlags,
        in surface: HostedSurface
    ) throws {
        let event = try #require(
            surface.window.keyEvent(
                .keyDown,
                characters: characters,
                modifiers: modifiers,
                code: code,
                isARepeat: false
            )
        )
        surface.window.missed = false
        surface.window.sendEvent(event)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    }

    private static func lines(_ surface: HostedSurface) -> [JSONValue]? {
        guard case let .object(outline)? = surface.reading.answer("outline({})"),
              case let .array(lines)? = outline["lines"]
        else { return nil }
        return lines
    }

    private static func member(_ value: JSONValue?, _ name: JSONName) -> JSONValue? {
        guard case let .object(members)? = value else { return nil }
        return members[name]
    }
}
