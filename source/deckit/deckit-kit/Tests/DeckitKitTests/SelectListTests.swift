//
//  SelectListTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// A select's long list holds the height of its rows at most and scrolls past them, as the web's menu does; a seat
// reads the rows it shows.
@Suite("Select list")
@MainActor
struct SelectListTests {
    // MARK: - Public
    @Test("a long list reads the rows it shows, and the rows past them once scrolled")
    func longListScrolls() throws {
        let items = (1...30).map { index in MenuItem("Family \(index)", isChecked: index == 1) {} }
        let list = MenuList(name: "Font", items: items, isListbox: true, maxRows: 10) { _ in }
        let reading = SurfaceReading(size: { CGSize(width: 300, height: 600) }) { _, _ in }
        let framed = list
            .frame(width: 300, height: 600, alignment: .topLeading)
            .coordinateSpace(.named(SurfaceReading.space))
            .onPreferenceChange(ReadParts.self) { parts in
                MainActor.assumeIsolated { reading.update(parts) }
            }
        let window = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 300, height: 600),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: framed)
        defer { window.close() }
        Self.settle(window)

        let first = try Self.options(reading)
        #expect(first.first == "Family 1")
        #expect((10...11).contains(first.count))
        #expect(!first.contains("Family 30"))

        let scroll = try #require(Self.scrollView(in: window.contentView))
        let end = (scroll.documentView?.frame.height ?? 0) - scroll.contentView.bounds.height
        scroll.contentView.scroll(to: CGPoint(x: 0, y: end))
        scroll.reflectScrolledClipView(scroll.contentView)
        Self.settle(window)

        let last = try Self.options(reading)
        #expect(last.last == "Family 30")
        #expect(!last.contains("Family 1"))
    }

    // MARK: - Private
    private static func settle(_ window: NSWindow) {
        window.contentView?.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    private static func options(_ reading: SurfaceReading) throws -> [String] {
        let outline = try #require(reading.answer("outline({})"))
        guard case let .object(top) = outline, case let .array(lines)? = top["lines"] else { return [] }
        return lines.compactMap { line in
            guard
                case let .object(members) = line,
                members["role"] == .string("option"),
                case let .string(name)? = members["name"]
            else { return nil }
            return name
        }
    }

    private static func scrollView(in view: NSView?) -> NSScrollView? {
        guard let view else { return nil }
        if let scroll = view as? NSScrollView { return scroll }
        return view.subviews.lazy.compactMap { subview in scrollView(in: subview) }.first
    }
}
