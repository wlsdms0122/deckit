//
//  HostWindowTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import AppKit
@testable import DeckitShell

// The host window, off screen and never ordered front: its size, its title and where it stands.
@Suite("HostWindow")
@MainActor
struct HostWindowTests {
    // MARK: - Test
    @Test("the host is the size and the title given, and stands off screen where it is put")
    func given() {
        // Given
        let host = Self.host()
        defer { host.close() }

        // When
        host.title = "Deck"

        // Then
        #expect(
            host.contentSize == CGSize(width: 400, height: 300) && host.window.title == "Deck"
                && host.frame.minX == -10000 && host.frame.minY == -10000,
            "the host is the size and the title given, and stands off screen where it is put"
        )
    }

    @Test("a host under a test is never shown or given the keyboard")
    func neverActivated() {
        // Given
        let host = Self.host()
        defer { host.close() }

        // When
        host.show()

        // Then
        #expect(
            !host.activates && !host.window.isVisible && !host.window.isKeyWindow,
            "a host under a test is never shown or given the keyboard"
        )
    }

    @Test("its content takes a new size and its top left stays where it is")
    func resized() {
        // Given
        let host = Self.host()
        defer { host.close() }

        // When
        host.setContentSize(CGSize(width: 500, height: 200))

        // Then
        #expect(
            host.contentSize == CGSize(width: 500, height: 200) && host.frame.minX == -10000
                && host.frame.minY == -10000,
            "its content takes a new size and its top left stays where it is"
        )
    }

    @Test("a floating host is clear, with no bar or buttons, its content all of it, and stands where it is put")
    func floating() {
        // Given
        let sut = Self.host(.floating)
        defer { sut.close() }

        // When
        let buttons = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton]
            .compactMap { sut.window.standardWindowButton($0) }

        // Then
        #expect(
            buttons.isEmpty && !sut.window.isOpaque && !sut.window.hasShadow && sut.window is NSPanel
                && sut.frame == CGRect(x: -10000, y: -10000, width: 400, height: 300),
            "a floating host is clear, with no bar or buttons, its content all of it, and stands where it is put"
        )
    }

    // MARK: - Private
    private static func host(_ kind: HostWindow.Kind = .titled) -> HostWindow {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let host = HostWindow(kind: kind, size: CGSize(width: 400, height: 300), title: "Host", activates: false)
        host.frame = CGRect(origin: CGPoint(x: -10000, y: -10000), size: host.frame.size)
        host.hide()

        return host
    }
}
