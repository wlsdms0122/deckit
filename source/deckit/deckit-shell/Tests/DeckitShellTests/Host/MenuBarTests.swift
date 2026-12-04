//
//  MenuBarTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import AppKit
@testable import DeckitShell

@Suite("NSMenu.menuBar")
@MainActor
struct MenuBarTests {
    // MARK: - Test
    @Test("the Edit menu sends the system's edit actions at their keys")
    func editMenuSendsTheEditActions() {
        // Given
        let sut = NSMenu.menuBar()

        // When
        let edit = sut.items.first { item in item.title == "Edit" }?.submenu?.items
            .filter { item in !item.isSeparatorItem }
        let keyed = edit?.map { item in "\(item.action.map(NSStringFromSelector) ?? "") \(item.keyEquivalent)" }

        // Then
        #expect(keyed == ["undo: z", "redo: Z", "cut: x", "copy: c", "paste: v", "selectAll: a"])
    }

    @Test("the app's menu quits at command Q, and the bar closes and minimizes no window")
    func appMenuQuitsAndNoWindowKeys() {
        // Given
        let sut = NSMenu.menuBar()

        // When
        let items = sut.items.flatMap { item in item.submenu?.items ?? [] }
        let actions = items.compactMap { item in item.action.map(NSStringFromSelector) }
        let quit = items.first { item in item.action == #selector(NSApplication.terminate(_:)) }

        // Then
        #expect(quit?.keyEquivalent == "q")
        #expect(!actions.contains("performClose:") && !actions.contains("performMiniaturize:"))
    }
}
