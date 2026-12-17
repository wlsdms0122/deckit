//
//  PartTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
import DeckitWire
@testable import DeckitKit

// The kit's token, theme and parts: the typed token as the JS token gives it, the shell's look in a view's
// environment, and a list of rows read as the web list is.
@Suite("Part")
@MainActor
struct PartTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    @Test("the typed token's values are the JS token's")
    func typedToken() {
        #expect(DeckitToken.controlRadius == 6)
        #expect(DeckitToken.body == TokenTypeStep(size: 13, weight: 400, lineHeight: 18.85))
        #expect(DeckitToken.press.response == 0.12)
        #expect(DeckitToken.light.background == Self.colour(0xff, 0xff, 0xff))
        #expect(DeckitToken.dark.background == Self.colour(0x1a, 0x1d, 0x21))
        #expect(DeckitToken.dark.hover == TokenColour(red: 0.502, green: 0.502, blue: 0.502, opacity: 0.14))
        #expect(DeckitToken.light.seats["blue"] == Self.colour(0x2a, 0x6f, 0xdb))
        #expect(DeckitToken.dark.seats["blue"] == Self.colour(0x4b, 0x8b, 0xf4))
        #expect(DeckitToken.seatColours == ["blue", "green", "orange", "purple", "pink", "teal"])
    }

    @Test("a look the shell tells reaches the environment of a view a window shows")
    func toldLook() async throws {
        let theme = ShellTheme(nil)
        var seen: [ShellLook] = []
        var heard: [ShellLook] = []
        theme.onChange { look in heard.append(look) }
        let root = LookRecorder { look in seen.append(look) }.modifier(ThemeEnvironment(theme: theme))
        let window = Self.window(NSHostingView(rootView: root))
        defer { window.close() }

        theme.heard(
            Channels.ShellTheme.change.name,
            .object(["theme": .object(["contentBg": .string("#ffffff")]), "fonts": .object(["size": .number(15)])])
        )
        for _ in 0..<20 where seen.last?.dark != false {
            try await Task.sleep(for: .milliseconds(10))
            window.contentView?.layoutSubtreeIfNeeded()
        }

        #expect(seen.first?.dark == true)
        #expect(seen.last == ShellLook(dark: false, textFont: nil, textSize: 15))
        #expect(heard == [ShellLook(dark: false, textFont: nil, textSize: 15)])
        #expect(theme.look.token == DeckitToken.light)
    }

    @Test("a list of rows reads as the web list does: the list by its name, each row by its role, name and states")
    func listReads() throws {
        let reading = SurfaceReading(size: { CGSize(width: 200, height: 100) }) { _, _ in }
        let list = DeckitList(["Ada", "Lin"], key: \.self, name: "Seats") { seat in
            DeckitRow(active: seat == "Ada") {
                Text(seat)
            }
            .read(role: "button", name: seat, states: [seat == "Ada" ? "pressed" : "not pressed"])
        }
        let hidden = DeckitList(["Kim"], key: \.self, role: "presentation") { seat in
            DeckitRow { Text(seat) }.read(role: "button", name: seat)
        }
        let root = VStack(spacing: 0) {
            list
            hidden
        }
        .frame(width: 200, alignment: .topLeading)
        .coordinateSpace(.named(SurfaceReading.space))
        .onPreferenceChange(ReadParts.self) { parts in
            MainActor.assumeIsolated { reading.update(parts) }
        }
        let window = Self.window(NSHostingView(rootView: root))
        defer { window.close() }

        let outline = try #require(reading.answer("outline({})"))
        let lines = try #require(Self.items(Self.member(outline, "lines")))
        let read = lines.map { line in
            [Self.member(line, "role"), Self.member(line, "name"), Self.member(line, "states")]
        }
        #expect(read == [
            [.string("list"), .string("Seats"), .array([])],
            [.string("button"), .string("Ada"), .array([.string("pressed"), .string("selected")])],
            [.string("button"), .string("Lin"), .array([.string("not pressed")])],
            [.string("button"), .string("Kim"), .array([])]
        ])
    }

    // MARK: - Private
    private static func colour(_ red: Double, _ green: Double, _ blue: Double) -> TokenColour {
        let channel = { (value: Double) in Double(String(format: "%.4f", value / 255)) ?? 0 }
        return TokenColour(red: channel(red), green: channel(green), blue: channel(blue), opacity: 1)
    }

    private static func window(_ view: NSView) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 200, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        return window
    }

    private static func member(_ value: JSONValue?, _ name: JSONName) -> JSONValue? {
        guard case let .object(members)? = value else { return nil }
        return members[name]
    }

    private static func items(_ value: JSONValue?) -> [JSONValue]? {
        guard case let .array(items)? = value else { return nil }
        return items
    }
}
