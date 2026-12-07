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

    // MARK: - Private
    private static func host() -> HostWindow {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let host = HostWindow(size: CGSize(width: 400, height: 300), title: "Host", activates: false)
        host.frame = CGRect(origin: CGPoint(x: -10000, y: -10000), size: host.frame.size)
        host.hide()

        return host
    }
}
