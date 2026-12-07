//
//  StageTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import AppKit
@testable import DeckitShell

// A stage with pages laid in a host window off screen, never ordered front: where it is placed, the views it lays in
// their order, what it takes off, and the page a press on the window reaches (`stage.js`).
@Suite("Stage")
@MainActor
struct StageTests {
    // MARK: - Test
    @Test("pages are laid in the window bottom to top, a press reaching the one the model reads")
    func laidInWindow() {
        // Given
        let host = Self.host()
        defer { host.close() }
        let (low, high, shown, cut, hidden) = (Page(), Page(), Page(), Page(), Page())
        let over = [(page: shown as any StagePage, frame: Self.rect(10, 10, 50, 50))]
        let stage = Stage(webPagesIn: { $0 === high ? over : [] })
        stage.place(in: host)
        let layers: [Stage.Layer] = [
            .page(low, rect: Self.rect(0, 0, 400, 300)),
            .material(.menu, rect: Self.rect(0, 0, 400, 300)),
            .page(high, rect: Self.rect(100, 100, 200, 100), input: [Self.rect(0, 0, 200, 80)]),
            .page(
                cut,
                rect: Self.rect(300, 0, 100, 100),
                clip: StageModel.Clip(rect: Self.rect(300, 0, 100, 100), cornerRadius: 20)
            ),
            .hidden(hidden)
        ]

        // When
        stage.lay(layers)

        // Then
        let points = [(150, 170), (5, 6), (150, 190), (120, 120), (398, 2), (350, 50), (399, 299)]
        let pages: [Page] = [low, high, shown, cut, hidden]
        let model = points.map { x, y in
            stage.hit(layers, at: Point(x: Double(x), y: Double(y))).flatMap { found in
                pages.firstIndex { $0 === found.page }
            }
        }
        let window = points.map { x, y in
            Self.pressed(stage, x, y).flatMap { view in pages.firstIndex { $0.view === view } }
        }
        #expect(
            stage.view.subviews.count == 5 && hidden.view.superview == nil && stage.shows(high)
                && !stage.shows(hidden) && model == [1, 0, 0, 2, 0, 3, 0] && window == model,
            "pages are laid in the window bottom to top, a press reaching the one the model reads"
        )
    }

    @Test("a stage is placed in its window where its bounds say, and fits it again as it resizes")
    func placed() {
        // Given
        let host = Self.host()
        defer { host.close() }
        let stage = Stage()
        var resized = 0
        stage.whenResized { resized += 1 }

        // When
        stage.place(in: host, bounds: { Rect(x: 0, y: 20, width: $0.width, height: $0.height - 20) })
        let first = stage.view.frame
        host.setContentSize(CGSize(width: 120, height: 90))

        // Then
        #expect(
            stage.window === host && first == CGRect(x: 0, y: 0, width: 400, height: 280)
                && stage.size == Size(width: 120, height: 70) && resized == 2,
            "a stage is placed in its window where its bounds say, and fits it again as it resizes"
        )
    }

    @Test("web pages gone from a page and a material left out are taken off as it is laid again")
    func takenOff() {
        // Given
        let host = Self.host()
        defer { host.close() }
        let (a, web) = (Page(), Page())
        var webPages = [(page: web as any StagePage, frame: Self.rect(2, 3, 4, 5))]
        let stage = Stage(webPagesIn: { $0 === a ? webPages : [] })
        stage.place(in: host)
        stage.lay([.page(a, rect: Self.rect(1, 1, 9, 9)), .material(.menu, rect: Self.rect(2, 2, 4, 3))])
        let before = stage.view.subviews.count

        // When
        webPages = []
        stage.relay()
        let relaid = stage.view.subviews.count
        stage.lay([.page(a, rect: Self.rect(1, 1, 9, 9))])

        // Then
        #expect(
            before == 3 && relaid == 2 && web.view.superview == nil && stage.view.subviews == [a.view],
            "web pages gone from a page and a material left out are taken off as it is laid again"
        )
    }

    @Test("reading a press lays nothing")
    func readingLaysNothing() {
        // Given
        let stage = Stage()
        let a = Page()

        // When
        let found = stage.hit([.page(a, rect: Self.rect(0, 0, 10, 10))], at: Point(x: 1, y: 1))

        // Then
        #expect(found?.page === a && stage.laid.isEmpty && a.view.superview == nil, "reading a press lays nothing")
    }

    @Test("a stage is hidden as asked, a closing window takes its pages off, and a closed stage leaves the window")
    func ended() {
        // Given
        let host = Self.host()
        let a = Page()
        let stage = Stage()
        var heard = 0
        stage.place(in: host, onClose: { heard += 1 })
        stage.lay([.page(a, rect: Self.rect(0, 0, 10, 10))])

        // When
        stage.show(false)
        let hidden = stage.view.isHidden
        host.close()
        let afterClose = (stage.laid.isEmpty, a.view.superview == nil, stage.window == nil, heard)
        stage.close()

        // Then
        #expect(
            hidden && afterClose == (true, true, true, 1) && stage.view.superview == nil,
            Comment(rawValue: "a stage is hidden as asked, a closing window takes its pages off, and a closed stage "
                + "leaves the window")
        )
    }

    // MARK: - Private
    // A page as a view that takes the pointer only inside its input region.
    final class Page: StagePage {
        let view: NSView = PageView()
        var isClosed = false
        var inputRegion: [CGRect]? {
            didSet { (view as? PageView)?.region = inputRegion }
        }
    }

    private final class PageView: NSView {
        var region: [CGRect]?
        override var isFlipped: Bool { true }

        override func hitTest(_ point: NSPoint) -> NSView? {
            let local = convert(point, from: superview)
            if let region, !region.contains(where: { $0.contains(local) }) { return nil }

            return super.hitTest(point)
        }
    }

    // The page's view a press at a point of the stage reaches in the window.
    private static func pressed(_ stage: Stage, _ x: Int, _ y: Int) -> NSView? {
        let point = stage.view.convert(CGPoint(x: x, y: y), to: stage.view.superview)

        return stage.view.hitTest(point).flatMap { $0 is PageView ? $0 : nil }
    }

    private static func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
        Rect(x: x, y: y, width: width, height: height)
    }

    private static func host() -> HostWindow {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let host = HostWindow(kind: .titled, size: CGSize(width: 400, height: 300), title: "Host", activates: false)
        host.frame = CGRect(origin: CGPoint(x: -10000, y: -10000), size: host.frame.size)
        host.hide()

        return host
    }
}
