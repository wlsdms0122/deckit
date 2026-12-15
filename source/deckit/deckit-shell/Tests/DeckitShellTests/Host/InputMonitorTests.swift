//
//  InputMonitorTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import AppKit
@testable import DeckitShell

// The input monitor over events made in the test and never posted to the machine: a key put into a page for a seat,
// and what its listeners hear.
@Suite("InputMonitor")
@MainActor
struct InputMonitorTests {
    // A page as a test stands it in: what it is handed, each a line.
    private final class RecordingPage: HostPage {
        // MARK: - Property
        var takes = true // what it answers of a key handed as unhandled
        private(set) var asked: [String] = []

        // MARK: - Lifecycle
        func pressed(_ event: NSEvent) -> Bool {
            asked.append("pressed \(event.keyCode)")
            return false
        }

        func unhandled(_ event: NSEvent, source: String?) -> Bool {
            asked.append("unhandled \(event.keyCode) \(source ?? "machine")")
            return takes
        }

        func pointed(_ event: NSEvent) {
            asked.append("pointed \(event.type.rawValue)")
        }
    }

    // A page that passes a key put on, as a test stands it in: the views and the sources it is handed, and what it is
    // given for each to go to where nothing takes it.
    private final class PassingPage: HostPage {
        // MARK: - Property
        private(set) var views: [ObjectIdentifier?] = []
        private(set) var sources: [String] = []
        private(set) var passed: [(NSEvent) -> Void] = []

        // MARK: - Lifecycle
        func pressed(_ event: NSEvent) -> Bool {
            false
        }

        func unhandled(_ event: NSEvent, source: String?) -> Bool {
            false
        }

        func unhandled(
            _ event: NSEvent,
            from view: NSView?,
            source: String,
            otherwise: @escaping (NSEvent) -> Void
        ) -> Bool {
            views.append(view.map(ObjectIdentifier.init))
            sources.append(source)
            passed.append(otherwise)
            return true
        }

        func pointed(_ event: NSEvent) {}
    }

    // MARK: - Test
    @Test("a key put into a page is handed to it as unhandled with its source, and goes no further")
    func putKey() throws {
        // Given
        let page = RecordingPage()
        let monitor = InputMonitor { _ in page }
        let event = try #require(Self.key(.keyDown, code: 0x00))
        var heard = 0
        monitor.listeners.append { _, _ in heard += 1 }

        // When
        monitor.putting(event, into: page, source: "seat 1")
        let took = monitor.took(event)
        let again = monitor.took(event)

        // Then
        #expect(
            took && !again && page.asked == ["unhandled 0 seat 1"] && heard == 1,
            "a key put into a page is handed to it as unhandled with its source, and goes no further"
        )
    }

    @Test("a key put into a view is handed to its page from that view, with its source and what was given for it")
    func putKeyFrom() throws {
        // Given
        let page = PassingPage()
        let monitor = InputMonitor { _ in page }
        let view = NSView()
        let event = try #require(Self.key(.keyDown, code: 0x0B))
        var otherwise: [UInt16] = []

        // When
        monitor.putting(event, into: page, from: view, source: "seat 1") { event in otherwise.append(event.keyCode) }
        let took = monitor.took(event)
        page.passed.forEach { $0(event) }

        // Then
        #expect(took && page.views == [ObjectIdentifier(view)], "the view put into: \(page.views)")
        #expect(page.sources == ["seat 1"] && otherwise == [0x0B], "passed on later, then to what was given for it")
    }

    @Test("a key put that its page does not take goes to what was given for it")
    func putKeyNotTaken() throws {
        // Given
        let page = RecordingPage()
        page.takes = false
        let monitor = InputMonitor { _ in page }
        let event = try #require(Self.key(.keyDown, code: 0x08))
        var otherwise: [UInt16] = []

        // When
        monitor.putting(event, into: page, source: "seat 1") { event in otherwise.append(event.keyCode) }
        let took = monitor.took(event)

        // Then
        #expect(
            took && page.asked == ["unhandled 8 seat 1"] && otherwise == [0x08],
            "a key put that its page does not take goes to what was given for it"
        )
    }

    @Test("a key and a press in no window are heard by the listeners with no page, and the press is kept")
    func noWindow() throws {
        // Given
        let page = RecordingPage()
        let monitor = InputMonitor { _ in page }
        let key = try #require(Self.key(.keyDown, code: 0x28))
        let press = try #require(
            NSEvent.mouseEvent(
                with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )
        )
        var heard: [String] = []
        monitor.listeners.append { event, under in heard.append("\(event.type.rawValue) \(under == nil)") }

        // When
        let tookKey = monitor.took(key)
        let tookPress = monitor.took(press)

        // Then
        #expect(
            !tookKey && !tookPress && heard == ["10 true", "1 true"] && monitor.press === press && page.asked.isEmpty,
            "a key and a press in no window are heard by the listeners with no page, and the press is kept"
        )
    }

    @Test("a key code reads as the web names it, and back")
    func keyCode() {
        #expect(
            KeyCode(0x28).name == "KeyK" && KeyCode(name: "ArrowUp")?.value == 0x7E && KeyCode(0x34).name
                == "Unidentified" && KeyCode(name: "Nothing") == nil,
            "a key code reads as the web names it, and back"
        )
    }

    // MARK: - Private
    private static func key(_ type: NSEvent.EventType, code: UInt16) -> NSEvent? {
        NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code
        )
    }
}
