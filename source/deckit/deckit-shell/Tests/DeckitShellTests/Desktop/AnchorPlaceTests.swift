//
//  AnchorPlaceTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/6/26.
//

import AppKit
import Testing
import Deck
import DeckitSystem
@testable import DeckitShell

@Suite("Anchor place")
@MainActor
struct AnchorPlaceTests {
    // MARK: - Property
    final class Page: StagePage {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
    }

    private let stage = RecordingStage()
    private let desktop: Desktop
    private let clock = Anchor(id: "clock", rect: Rect(x: 100, y: 2, width: 60, height: 16), mod: "clock")

    // MARK: - Initializer
    init() {
        desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
    }

    // MARK: - Test
    @Test("an anchor stands at its rect from its window's content, a titled window's under its title bar")
    func fromContent() throws {
        // Given
        window(1)
        band(2)
        // When
        desktop.setAnchors(1, [Anchor(id: "field", rect: Rect(x: 10, y: 10, width: 80, height: 24), mod: "a")])
        desktop.setAnchors(2, [clock])
        desktop.setAnchors(9, [Anchor(id: "none", rect: Rect(x: 0, y: 0, width: 1, height: 1), mod: "z")])
        // Then
        let frame = try #require(desktop.manager.frameOf(1))
        let content = Rect(x: frame.x + 10, y: frame.y + Layout.titleBarHeight + 10, width: 80, height: 24)
        let edge = try #require(desktop.panelsNow().first { $0.id == 2 }?.frame)
        #expect(standing().map(\.id) == ["field", "clock"], "none of a window not open")
        #expect(standing().first?.rect == content)
        #expect(standing().last?.rect == Rect(x: edge.x + 100, y: edge.y + 2, width: 60, height: 16))
    }

    @Test("the anchors a mod tells stand in place of those it told before, a window's off every screen nowhere")
    func replaced() {
        // Given
        window(1)
        band(2)
        desktop.setAnchors(1, [Anchor(id: "field", rect: Rect(x: 10, y: 10, width: 80, height: 24), mod: "a")])
        desktop.setAnchors(2, [clock])
        // When
        desktop.setAnchors(2, [Anchor(id: "bell", rect: Rect(x: 20, y: 2, width: 24, height: 16), mod: "bell")])
        desktop.minimize(1)
        // Then
        #expect(standing().map(\.id) == ["bell"])
    }

    @Test("a window's anchors go as it closes and stand not as one of its id opens again")
    func closes() {
        // Given
        band(2)
        desktop.setAnchors(2, [clock])
        // When
        desktop.close(2)
        band(2)
        // Then
        #expect(standing().isEmpty)
    }

    @Test("an anchor given to another mod is refused a view, one given to its mod or told by no window is not")
    func refused() {
        // Given
        band(2)
        // When
        desktop.setAnchors(2, [clock])
        // Then
        #expect(desktop.refusesAnchor("bell", Anchor.Name(mod: "bar", id: "clock")), "another mod's")
        #expect(!desktop.refusesAnchor("clock", Anchor.Name(mod: "bar", id: "clock")), "its mod's")
        #expect(!desktop.refusesAnchor("bell", Anchor.Name(mod: "bar", id: "gone")), "told by no window")
    }

    @Test("a view whose anchor becomes another mod's stands nowhere until it is its own again")
    func foreign() {
        // Given
        band(2)
        desktop.setAnchors(2, [clock])
        view(3)
        var bell = clock
        bell.mod = "bell"
        // When
        desktop.setAnchors(2, [bell])
        let other = at(3)
        desktop.setAnchors(2, [clock])
        // Then
        #expect(other == nil, "nowhere while another mod's")
        #expect(at(3) != nil, "stands as its own again")
    }

    @Test("a view goes as its anchor goes, stands again as it is told again, and goes with the window that tells it")
    func again() {
        // Given
        band(2)
        desktop.setAnchors(2, [clock])
        view(3)
        let first = at(3)
        // When
        desktop.setAnchors(2, [])
        let gone = (at: at(3), shown: desktop.state(of: 3)?.shown)
        desktop.setAnchors(2, [clock])
        let back = at(3)
        desktop.close(2)
        // Then
        #expect(first != nil, "stands under its anchor")
        #expect(gone.at == nil && gone.shown == false, "nowhere and told not shown as its anchor goes")
        #expect(back == first, "stands again as told again")
        #expect(at(3) == nil, "nowhere as the window that tells it closes")
    }

    @Test("a view's content is laid over the panel windows at an edge, cut to its corners, its material under it")
    func laid() throws {
        // Given
        let contents = (band: Page(), view: Page(), other: Page())
        let page = Page()
        band(2)
        desktop.setAnchors(2, [clock])
        view(3, page: page)
        band(4)
        desktop.setContent(2, contents.band)
        desktop.setContent(3, contents.view)
        desktop.setContent(4, contents.other)
        // When
        let frame = try #require(at(3))
        let shown = try #require(laidAt(contents.view))
        let next = try #require(laidAt(contents.other))
        let edge = try #require(laidAt(contents.band))
        // Then
        #expect(shown.index > next.index && next.index > edge.index, "over the panel windows at an edge")
        #expect(shown.rect == frame, "at its frame")
        withKnownIssue("the content of a view is laid uncut") {
            #expect(shown.clip == StageModel.Clip(rect: frame, cornerRadius: 12), "cut to its corners")
        }
        guard case let .material(material, rect, radius, _) = stage.laid[shown.index - 1] else {
            Issue.record("a material under it")
            return
        }
        #expect(material == .popover && rect == frame && radius == 12, "its material under it, rounded by 12")
        #expect(laidAt(page)?.rect == frame, "its mod's page at the view")
    }

    // MARK: - Private
    // Where `page` lies in what the stage was laid last, from the bottom, at its rect and clip.
    private func laidAt(_ page: Page) -> (index: Int, rect: Rect, clip: StageModel.Clip?)? {
        for (index, layer) in stage.laid.enumerated() {
            if case let .page(laid, rect, clip, _, _, _) = layer, laid === page { return (index, rect, clip) }
        }
        return nil
    }

    // Every anchor that stands, in the order its window opened.
    private func standing() -> [Anchored.Told<Int>] {
        Anchored.standingOf(desktop.bounds, desktop.openedNow().opened).anchors
    }

    // The frame `id` stands at, on some seat's screen.
    private func at(_ id: Int) -> Rect? {
        desktop.panelsNow().first { $0.id == id }?.frame
    }

    private func window(_ id: Int) {
        desktop.open(
            id,
            mod: "a",
            name: "w\(id)",
            page: nil,
            size: Size(width: 400, height: 300),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "w\(id)",
            activates: true
        )
    }

    // A panel window of `bar` in the bar.
    private func band(_ id: Int) {
        desktop.openPanel(id, mod: "bar", name: "w\(id)", size: Size(width: 200, height: 20))
    }

    // A view of `clock` under the anchor `clock` of `bar`, its mod's page `page`, opened activating for nobody.
    private func view(_ id: Int, page: Page? = nil) {
        desktop.openPanel(
            id,
            mod: "clock",
            name: "v\(id)",
            page: page,
            size: Size(width: 320, height: 200),
            anchor: Anchor.Name(mod: "bar", id: "clock"),
            activates: false
        )
    }
}
