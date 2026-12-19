//
//  BrowserPartTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import AppKit
import SwiftUI
import Testing
import Deck
@testable import DeckitKit

// The parts the Browser lays, each read by a seat as its web part reads, and the steps their keys take.
@Suite("Browser part")
@MainActor
struct BrowserPartTests {
    // MARK: - Property
    private static let tabs = [
        TreeNode(
            "news",
            label: "News",
            children: [TreeNode("today", label: "Today"), TreeNode("world", label: "World")]
        ),
        TreeNode("mail", label: "Mail")
    ]

    // MARK: - Public
    @Test("a split view with a tree reads as the page's: sidebar, toggle, separator, tree and its items, main")
    func splitTreeReads() throws {
        let root = DeckitSplitView(width: .constant(240), isCollapsed: .constant(false), name: "Tabs") {
            DeckitTree(
                Self.tabs,
                selection: .constant("today"),
                expanded: .constant(["news"]),
                name: "Tabs"
            ) { node, _ in
                Text(node.label)
            }
        } content: {
            Text("Page")
        }
        .frame(width: 700, height: 400)
        let read = try Self.lines(root).map { line in
            [Self.member(line, "role"), Self.member(line, "name"), Self.member(line, "states")]
        }
        let none: JSONValue = .array([])
        let states = { (words: [String]) in JSONValue.array(words.map(JSONValue.string)) }
        #expect(read == [
            [.string("complementary"), .string("Tabs"), none],
            [.string("tree"), .string("Tabs"), none],
            [.string("treeitem"), .string("News"), states(["expanded"])],
            [.string("treeitem"), .string("Today"), states(["selected"])],
            [.string("treeitem"), .string("World"), none],
            [.string("treeitem"), .string("Mail"), none],
            [.string("separator"), .string("Tabs"), none],
            [.string("main"), nil, none],
            [.string("button"), .string("Hide Tabs"), states(["expanded"])]
        ])
    }

    @Test("a tree shows a group's items only while it is unfolded, each a step in")
    func treeLines() {
        let folded = DeckitTree<EmptyView>.lines(Self.tabs, expanded: [])
        #expect(folded.map(\.node.id) == ["news", "mail"])
        let open = DeckitTree<EmptyView>.lines(Self.tabs, expanded: ["news"])
        #expect(open.map(\.node.id) == ["news", "today", "world", "mail"])
        #expect(open.map(\.depth) == [0, 1, 1, 0])
        #expect(open[1].parent == "news")
    }

    @Test("a tree's arrows step among the rows, unfold and step in, fold and step out")
    func treeSteps() {
        let step = { (key: KeyEquivalent, lead: String?, expanded: Set<String>) in
            let lines = DeckitTree<EmptyView>.lines(Self.tabs, expanded: expanded)
            return DeckitTree<EmptyView>.step(key, lead: lead, lines: lines, expanded: expanded)
        }
        #expect(step(.downArrow, nil, []) == TreeStep(selection: "news", expanded: []))
        #expect(step(.downArrow, "news", []) == TreeStep(selection: "mail", expanded: []))
        #expect(step(.downArrow, "mail", []) == TreeStep(selection: "mail", expanded: []))
        #expect(step(.rightArrow, "news", []) == TreeStep(selection: "news", expanded: ["news"]))
        #expect(step(.rightArrow, "news", ["news"]) == TreeStep(selection: "today", expanded: ["news"]))
        #expect(step(.leftArrow, "world", ["news"]) == TreeStep(selection: "news", expanded: ["news"]))
        #expect(step(.leftArrow, "news", ["news"]) == TreeStep(selection: "news", expanded: []))
        #expect(step(.end, "news", ["news"]) == TreeStep(selection: "mail", expanded: ["news"]))
        #expect(step(.upArrow, "mail", ["news"]) == TreeStep(selection: "world", expanded: ["news"]))
    }

    @Test("a split view's sidebar keeps within its bounds and leaves the content its room")
    func splitWidths() {
        #expect(DeckitSplitView<EmptyView, EmptyView>.drawn(100, total: 1200) == 240)
        #expect(DeckitSplitView<EmptyView, EmptyView>.drawn(300, total: 1200) == 300)
        #expect(DeckitSplitView<EmptyView, EmptyView>.drawn(900, total: 1200) == 720)
        #expect(DeckitSplitView<EmptyView, EmptyView>.drawn(500, total: 800) == 432)
        #expect(DeckitSplitView<EmptyView, EmptyView>.drawn(500, total: 400) == 240)
    }

    @Test("an address field reads as the page's combobox, closed while nothing is typed")
    func comboboxReads() throws {
        let root = DeckitCombobox(
            text: .constant("deckit"),
            candidates: ["deckit.dev", "deckit.dev/mods"],
            key: \.self,
            label: "Address",
            labelOf: { $0 },
            choose: { _ in }
        ) { candidate, _ in
            Text(candidate)
        }
        let read = try Self.lines(root).map { line in
            [Self.member(line, "role"), Self.member(line, "name"), Self.member(line, "states")]
        }
        let states = JSONValue.array(["not expanded", "haspopup=listbox", "value \"deckit\""].map(JSONValue.string))
        #expect(read == [[.string("combobox"), .string("Address"), states]])
    }

    @Test("a combobox's arrows step its candidates, down to the last, up from the first back to the text")
    func comboboxSteps() {
        let keys = ["a", "b", "c"]
        let step = { (active: String?, by: Int) in
            DeckitCombobox<String, String, EmptyView>.stepped(active, by: by, keys: keys)
        }
        #expect(step(nil, 1) == "a")
        #expect(step("a", 1) == "b")
        #expect(step("c", 1) == "c")
        #expect(step("b", -1) == "a")
        #expect(step("a", -1) == nil)
        #expect(step(nil, -1) == nil)
    }

    @Test("a find bar reads as the page's: its field, the case toggle, the count, previous, next and close")
    func findBarReads() throws {
        let root = DeckitFindBar(
            text: .constant("kit"),
            matchesCase: .constant(true),
            active: 2,
            matches: 5,
            next: {},
            previous: {},
            done: {}
        )
        let read = try Self.lines(root).map { line in
            [Self.member(line, "role"), Self.member(line, "name"), Self.member(line, "states")]
        }
        let none: JSONValue = .array([])
        let states = { (words: [String]) in JSONValue.array(words.map(JSONValue.string)) }
        #expect(read == [
            [.string("textbox"), .string("Find in page"), states(["value \"kit\""])],
            [.string("button"), .string("Match case"), states(["pressed"])],
            [.string("text"), .string("2/5"), nil],
            [.string("button"), .string("Previous (⇧↩)"), none],
            [.string("button"), .string("Next (↩)"), none],
            [.string("button"), .string("Close"), none]
        ])
    }

    @Test("a find bar's count is blank before a word, 0/0 where nothing is found and a dash before the first is shown")
    func findBarCounts() {
        #expect(DeckitFindBar.count(text: "", active: 1, matches: 3) == "")
        #expect(DeckitFindBar.count(text: "kit", active: 0, matches: 0) == "0/0")
        #expect(DeckitFindBar.count(text: "kit", active: 0, matches: 3) == "\u{2013}/3")
        #expect(DeckitFindBar.count(text: "kit", active: 2, matches: 3) == "2/3")
    }

    @Test("a popover reads as the page's dialog under its anchor while it is open, and is gone while it is not")
    func popoverReads() throws {
        let popover = { (isOpen: Bool) in
            VStack(alignment: .leading) {
                DeckitButton("Downloads") {}
                    .deckitPopover(isPresented: .constant(isOpen), name: "Downloads") {
                        Text("Nothing downloaded")
                    }
                Spacer()
            }
            .frame(height: 300)
            .modifier(PresentationLayer(open: OpenPresentations()))
        }
        let named = { (lines: [JSONValue]) in
            lines.map { [Self.member($0, "role"), Self.member($0, "name")] }
        }
        let dialog: [JSONValue?] = [.string("dialog"), .string("Downloads")]
        #expect(try named(Self.lines(popover(true))).contains(dialog))
        #expect(try !named(Self.lines(popover(false))).contains(dialog))
    }

    @Test("a colour picker reads as the page's: its area and hue strip as sliders with their values, its hex field")
    func colorPickerReads() throws {
        let colour = try #require(PickedColour(hex: "#4b8bf4"))
        let root = DeckitColorPicker(colour: .constant(colour))
        let read = try Self.lines(root).map { line in
            [Self.member(line, "role"), Self.member(line, "name"), Self.member(line, "states")]
        }
        let value = { (text: String) in JSONValue.array([.string("value \"\(text)\"")]) }
        #expect(read.contains([.string("slider"), .string("Saturation and brightness"), value("#4b8bf4")]))
        #expect(read.contains([.string("slider"), .string("Hue"), value("217")]))
        #expect(read.contains { $0.first == .string("textbox") && $0.dropFirst().first == .string("Hex") })
    }

    @Test("a colour modal reads as the page's: a dialog of its title, the picker, its Cancel and Use colour buttons")
    func colorModalReads() throws {
        let colour = try #require(PickedColour(hex: "#4b8bf4"))
        let root = DeckitColorModal(colour: colour) { _ in }
            .frame(height: 400)
        let read = try Self.lines(root).map { line in
            [Self.member(line, "role"), Self.member(line, "name")]
        }
        #expect(read.first == [.string("dialog"), .string("Pick a colour")])
        #expect(read.contains([.string("heading"), .string("Pick a colour")]))
        #expect(read.contains([.string("slider"), .string("Saturation and brightness")]))
        #expect(read.contains([.string("textbox"), .string("Hex")]))
        let buttons = read.filter { $0.first == .string("button") }.compactMap(\.last)
        #expect(buttons.suffix(2) == [.string("Cancel"), .string("Use colour")])
    }

    @Test("a picked colour's hex comes back as it was typed, short or long, and nothing else is a colour")
    func pickedColourHex() {
        #expect(PickedColour(hex: "#4b8bf4")?.hex == "#4b8bf4")
        #expect(PickedColour(hex: "FFF")?.hex == "#ffffff")
        #expect(PickedColour(hex: " #0f0 ")?.hex == "#00ff00")
        #expect(PickedColour(hex: "#000000")?.hex == "#000000")
        #expect(PickedColour(hue: 0, saturation: 1, value: 1).hex == "#ff0000")
        #expect(PickedColour(hue: 240, saturation: 1, value: 1).hex == "#0000ff")
        #expect(PickedColour(hex: "#12345") == nil)
        #expect(PickedColour(hex: "#ggg") == nil)
    }

    // MARK: - Private
    private static func lines(_ root: some View) throws -> [JSONValue] {
        let reading = SurfaceReading(size: { CGSize(width: 700, height: 600) }) { _, _ in }
        let framed = root
            .frame(width: 700, alignment: .topLeading)
            .coordinateSpace(.named(SurfaceReading.space))
            .onPreferenceChange(ReadParts.self) { parts in
                MainActor.assumeIsolated { reading.update(parts) }
            }
        let window = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 700, height: 600),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: framed)
        window.contentView?.layoutSubtreeIfNeeded()
        defer { window.close() }
        let outline = try #require(reading.answer("outline({})"))
        guard case let .array(lines)? = member(outline, "lines") else { return [] }
        return lines
    }

    private static func member(_ value: JSONValue?, _ name: JSONName) -> JSONValue? {
        guard case let .object(members)? = value else { return nil }
        return members[name]
    }
}
