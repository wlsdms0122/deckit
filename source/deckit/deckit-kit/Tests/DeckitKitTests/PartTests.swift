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
// environment, a list of rows read as the web list is, and the parts Mods uses read as the web parts are.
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
        #expect(DeckitToken.enter == TokenMotion(response: 0.2, fade: 0.269))
        #expect(DeckitToken.exit == TokenMotion(response: 0.16, fade: 0.169))
        #expect(DeckitToken.move == TokenMotion(response: 0.19, fade: 0.279))
        #expect(DeckitToken.light.background == Self.colour(0xff, 0xff, 0xff))
        #expect(DeckitToken.dark.background == Self.colour(0x1a, 0x1d, 0x21))
        #expect(DeckitToken.dark.hover == TokenColour(red: 0.502, green: 0.502, blue: 0.502, opacity: 0.14))
        #expect(DeckitToken.light.seats["blue"] == Self.colour(0x2a, 0x6f, 0xdb))
        #expect(DeckitToken.dark.seats["blue"] == Self.colour(0x4b, 0x8b, 0xf4))
        #expect(DeckitToken.seatColours == ["blue", "green", "orange", "purple", "pink", "teal"])
        #expect(DeckitToken.floatMargin == 8)
        #expect(DeckitToken.floatRoom == 32)
        #expect(DeckitToken.floatRadius == 24)
        #expect(DeckitToken.light.glassColour == TokenColour(red: 1, green: 1, blue: 1, opacity: 0.3))
        #expect(DeckitToken.dark.glass == 0.6)
    }

    @Test("the tones' fills and inks are the JS token's in each look")
    func toneColours() {
        for look in [DeckitToken.light, DeckitToken.dark] {
            #expect(look.ok == Self.colour(0x2e, 0xb6, 0x7d))
            #expect(look.warn == Self.colour(0xec, 0xb2, 0x2e))
            #expect(look.alert == Self.colour(0xe0, 0x1e, 0x5a))
        }
        #expect(DeckitToken.light.warnInk == Self.colour(0x8a, 0x61, 0x00))
        #expect(DeckitToken.light.alertInk == Self.colour(0xc4, 0x17, 0x4d))
        #expect(DeckitToken.dark.warnInk == Self.colour(0xec, 0xb2, 0x2e))
        #expect(DeckitToken.dark.alertInk == Self.colour(0xff, 0x5c, 0x86))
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

    @Test("the look's text font is the first installed family it lists, the system's for a generic one or none")
    func lookTextFont() {
        let listed = ShellLook(dark: true, textFont: "'No Such Family', Helvetica, sans-serif", textSize: nil)
        let generic = ShellLook(dark: true, textFont: "system-ui, Helvetica", textSize: nil)
        let none = ShellLook(dark: true, textFont: nil, textSize: nil)
        let system = NSFont.systemFont(ofSize: 12)

        #expect(listed.textFont(size: 12).familyName == "Helvetica")
        #expect(listed.textFont(size: 12).pointSize == 12)
        #expect(generic.textFont(size: 12).familyName == system.familyName)
        #expect(none.textFont(size: 12).familyName == system.familyName)
    }

    @Test("each icon the kit draws by a web name has a symbol that draws, and a name it has none of is not drawn")
    func icons() {
        let missing = DeckitIcon.symbols.filter { _, symbol in
            NSImage(systemSymbolName: symbol, accessibilityDescription: nil) == nil
        }

        #expect(missing.isEmpty)
        #expect(DeckitIcon.draws("chevronDown"))
        #expect(!DeckitIcon.draws("noSuchIcon"))
    }

    @Test("a theme listener let go by its off hears no change after, and the others still hear")
    func lookListenerOff() {
        let theme = ShellTheme(nil)
        var first: [ShellLook] = []
        var second: [ShellLook] = []
        let off = theme.onChange { look in first.append(look) }
        theme.onChange { look in second.append(look) }

        off()
        theme.heard(Channels.ShellTheme.change.name, .object(["fonts": .object(["size": .number(15)])]))

        #expect(first.isEmpty)
        #expect(second.map(\.textSize) == [15])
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

    @Test("a listbox reads as the web listbox does: by its name, never focused, each option by its name, one selected")
    func listboxReads() throws {
        let reading = SurfaceReading(size: { CGSize(width: 200, height: 100) }) { _, _ in }
        let root = DeckitListbox(
            ["One", "Two"],
            key: \.self,
            active: .constant("Two"),
            name: "Spaces",
            label: { $0 }
        ) { space, _ in
            DeckitRow(space)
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
        #expect(read.filter { $0[0] != .string("text") } == [
            [.string("listbox"), .string("Spaces"), .array([])],
            [.string("option"), .string("One"), .array([])],
            [.string("option"), .string("Two"), .array([.string("selected")])]
        ])
    }

    @Test("the parts Mods and Notifications use read as the web parts do: by role, a name it has, states, words")
    func partsRead() throws {
        let reading = SurfaceReading(size: { CGSize(width: 400, height: 600) }) { _, _ in }
        let root = VStack(spacing: 0) {
            DeckitTitleBar("Mods") {
                DeckitField(text: .constant("ad"), placeholder: "Search", clearable: true) { EmptyView() }
            }
            DeckitEmptyState(title: "No mods to open", hint: "Install a mod in Settings.") {
                EmptyView()
            } actions: {
                DeckitButton("Open Settings", size: .small, variant: .primary) {}
            }
            DeckitNotice("Could not list the mods.", details: "gone", action: PartAction("Try Again") {})
            DeckitNotice("Look out.", kind: .warning)
            DeckitToast("Could not open it.", kind: .failure) {}
            DeckitToast("Opened.") {}
            DeckitAppIcon("", size: .grid, alt: "Seats")
            DeckitAppIcon("", size: .grid)
            DeckitIconButton(symbol: "xmark", title: "Remove", size: .small, muted: true) {}
        }
        .frame(width: 400, alignment: .topLeading)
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
        let none: JSONValue = .array([])
        #expect(read == [
            [.string("toolbar"), .string("Mods"), none],
            [.string("text"), .string("Mods"), nil],
            [.string("textbox"), .string("Search"), .array([.string("value \"ad\"")])],
            [.string("button"), .string("Clear"), none],
            [.string("text"), .string("No mods to open"), nil],
            [.string("text"), .string("Install a mod in Settings."), nil],
            [.string("button"), .string("Open Settings"), none],
            [.string("text"), .string("Open Settings"), nil],
            [.string("alert"), nil, none],
            [.string("text"), .string("Could not list the mods."), nil],
            [.string("button"), .string("Details"), none],
            [.string("button"), .string("Try Again"), none],
            [.string("text"), .string("Try Again"), nil],
            [.string("text"), .string("Look out."), nil],
            [.string("alert"), nil, none],
            [.string("text"), .string("Could not open it."), nil],
            [.string("button"), .string("Close"), none],
            [.string("status"), nil, none],
            [.string("text"), .string("Opened."), nil],
            [.string("img"), .string("Seats"), none],
            [.string("button"), .string("Remove"), none]
        ])
    }

    @Test("a spinner turns once each 750 ms, a quarter of a turn at a quarter of it")
    func spinnerTurns() {
        #expect(DeckitSpinner.angle(at: 0).degrees == 0)
        #expect(abs(DeckitSpinner.angle(at: 0.1875).degrees - 90) < 0.0001)
        #expect(abs(DeckitSpinner.angle(at: 0.75 + 0.375).degrees - 180) < 0.0001)
    }

    @Test("a quick pick reads as the web's: an expanded combobox, a listbox, its options, a heading no line")
    func quickPickReads() throws {
        let reading = SurfaceReading(size: { CGSize(width: 300, height: 300) }) { _, _ in }
        let heard = HeardHeights()
        let root = DeckitQuickPick(
            ["Open", "Mail", "Notes"],
            key: \.self,
            text: .constant("o"),
            active: .constant("Notes"),
            placeholder: "Switch to",
            kind: { $0 == "Open" ? .heading : .option },
            label: { $0 },
            pick: { _ in },
            height: { heard.heights.append($0) },
            tallest: 400
        ) { item, _ in
            DeckitRow(item)
        }
        .frame(width: 300, alignment: .topLeading)
        .coordinateSpace(.named(SurfaceReading.space))
        .onPreferenceChange(ReadParts.self) { parts in
            MainActor.assumeIsolated { reading.update(parts) }
        }
        let window = Self.window(NSHostingView(rootView: root))
        defer { window.close() }
        Self.settle(window.contentView ?? NSView())

        let lines = try #require(Self.items(Self.member(reading.answer("outline({})"), "lines")))
        let read = lines.map { line in
            [Self.member(line, "role"), Self.member(line, "name")]
        }
        #expect(read.filter { $0[0] != .string("text") } == [
            [.string("combobox"), .string("Switch to")],
            [.string("listbox"), .string("Switch to")],
            [.string("option"), .string("Mail")],
            [.string("option"), .string("Notes")]
        ])
        let field = try #require(lines.first { Self.member($0, "role") == .string("combobox") })
        #expect(Self.member(field, "states").map { "\($0)" }?.contains("expanded") == true)
        let notes = try #require(lines.first { Self.member($0, "name") == .string("Notes") })
        #expect(Self.member(notes, "states") == .array([.string("selected")]))
        let last = try #require(heard.heights.last)
        #expect(last > 44 && last <= 400)
    }

    @Test("a quick pick's arrows step over its options, past a heading or a disabled one, staying at either end")
    func quickPickSteps() {
        let kinds: [QuickPickKind] = [.heading, .option, .disabled, .option, .heading, .option]
        #expect(DeckitQuickPick<String, String, EmptyView>.stepped(from: nil, by: 1, kinds: kinds) == 1)
        #expect(DeckitQuickPick<String, String, EmptyView>.stepped(from: nil, by: -1, kinds: kinds) == 5)
        #expect(DeckitQuickPick<String, String, EmptyView>.stepped(from: 1, by: 1, kinds: kinds) == 3)
        #expect(DeckitQuickPick<String, String, EmptyView>.stepped(from: 3, by: 1, kinds: kinds) == 5)
        #expect(DeckitQuickPick<String, String, EmptyView>.stepped(from: 5, by: 1, kinds: kinds) == 5)
        #expect(DeckitQuickPick<String, String, EmptyView>.stepped(from: 1, by: -1, kinds: kinds) == 1)
        #expect(DeckitQuickPick<String, String, EmptyView>.stepped(from: nil, by: 1, kinds: [.heading]) == nil)
    }

    @Test("a quick pick that drags marks its field's row a drag region, its chip and text field too, not its list")
    func quickPickDrags() throws {
        let regions = SurfaceDragRegions()
        let root = DeckitQuickPick(
            ["Mail", "Notes"],
            key: \.self,
            text: .constant(""),
            active: .constant(nil),
            placeholder: "Switch to",
            label: { $0 },
            pick: { _ in },
            scope: QuickPickScope("Apps"),
            drags: true
        ) { item, _ in
            DeckitRow(item)
        }
        .frame(width: 200, height: 100, alignment: .topLeading)
        .coordinateSpace(.named(SurfaceReading.space))
        .onPreferenceChange(DragRegions.self) { rects in
            MainActor.assumeIsolated { regions.rects = rects }
        }
        let hosting = NSHostingView(rootView: root)
        let window = Self.window(hosting)
        defer { window.close() }
        Self.settle(hosting)

        let rect = try #require(regions.rects.first)
        #expect(regions.rects.count == 1 && rect.minY == 0 && rect.width == 200 && rect.height >= 44)
        #expect(regions.drags(at: CGPoint(x: 4, y: 22), button: 0))
        #expect(!regions.drags(at: CGPoint(x: 4, y: 22), button: 2))
        #expect(regions.drags(at: CGPoint(x: 150, y: 22), button: 0))
        #expect(!regions.drags(at: CGPoint(x: 100, y: 70), button: 0))
    }

    @Test("a modal on glass reads as a dialog by its name, the window the card and the float room around it")
    func modalReads() throws {
        let reading = SurfaceReading(size: { CGSize(width: 300, height: 200) }) { _, _ in }
        let root = DeckitModal(name: "Apps") { DeckitRow("Mail") }
            .frame(width: 300, height: 200)
            .coordinateSpace(.named(SurfaceReading.space))
            .onPreferenceChange(ReadParts.self) { parts in
                MainActor.assumeIsolated { reading.update(parts) }
            }
        let window = Self.window(NSHostingView(rootView: root))
        defer { window.close() }

        let lines = try #require(Self.items(Self.member(reading.answer("outline({})"), "lines")))
        #expect(lines.compactMap { Self.member($0, "role") }.prefix(1) == [.string("dialog")])
        #expect(Self.member(lines.first, "name") == .string("Apps"))
        #expect(DeckitModal<EmptyView>.windowHeight(card: 100) == 164)
    }

    @Test("an inline edit while editing reads as the page's field: a textbox by its name, focused, with its value")
    func inlineEditReads() throws {
        let surface = HostedSurface(
            DeckitInlineEdit("Work", isEditing: .constant(true), name: "Space name") { _ in nil }
        )
        defer { surface.window.close() }
        surface.window.orderFrontRegardless()
        surface.window.makeKey()
        Self.settle(surface.hosting)
        let line = try #require(Self.items(Self.member(surface.reading.answer("outline({})"), "lines"))?.first)
        #expect(Self.member(line, "role") == .string("textbox"))
        #expect(Self.member(line, "name") == .string("Space name"))
        #expect(Self.member(line, "states") == .array([.string("focused"), .string("value \"Work\"")]))
        let client = try #require(surface.window.firstResponder as? NSTextInputClient)
        client.insertText("Home", replacementRange: NSRange(location: NSNotFound, length: 0))
        Self.settle(surface.hosting)
        let typed = try #require(Self.items(Self.member(surface.reading.answer("outline({})"), "lines"))?.first)
        #expect(Self.member(typed, "states") == .array([.string("focused"), .string("value \"Home\"")]))
    }

    // MARK: - Private
    private static func colour(_ red: Double, _ green: Double, _ blue: Double) -> TokenColour {
        let channel = { (value: Double) in Double(String(format: "%.4f", value / 255)) ?? 0 }
        return TokenColour(red: channel(red), green: channel(green), blue: channel(blue), opacity: 1)
    }

    // The events sent so far handled and `view` laid out again.
    private static func settle(_ view: NSView) {
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        view.layoutSubtreeIfNeeded()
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
