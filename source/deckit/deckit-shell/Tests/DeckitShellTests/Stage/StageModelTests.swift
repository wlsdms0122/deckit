//
//  StageModelTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Foundation
@testable import DeckitShell

// What a stage lays, in what order, where, cut to what and shown or not, each page's web pages over it, the
// materials among them, and the page a press reaches as read from a list of layers (`stage.js`).
@Suite("StageModel")
struct StageModelTests {
    // MARK: - Test
    @Test("pages are laid bottom to top, a hidden one hidden")
    func order() {
        // Given
        let (backdrop, a, b, frame) = (Page(1), Page(2), Page(3), Page(4))

        // When
        let laid = Self.laid([
            .page(backdrop, rect: Self.rect(0, 0, 10, 10)),
            .page(a, rect: Self.rect(0, 0, 10, 10)),
            .hidden(b),
            .page(frame, rect: Self.rect(0, 0, 3, 10))
        ])

        // Then
        #expect(
            laid == [
                Self.page(backdrop, Self.rect(0, 0, 10, 10)),
                Self.page(a, Self.rect(0, 0, 10, 10)),
                .hidden(b),
                Self.page(frame, Self.rect(0, 0, 3, 10))
            ],
            "pages are laid bottom to top, a hidden one hidden"
        )
    }

    @Test("a page's web pages are laid just over it, where their elements are in it")
    func webPagesOver() {
        // Given
        let (backdrop, a, frame, web) = (Page(1), Page(2), Page(4), Page(5))

        // When
        let laid = Self.laid(
            [
                .page(backdrop, rect: Self.rect(0, 0, 10, 10)),
                .page(a, rect: Self.rect(1, 1, 9, 9)),
                .page(frame, rect: Self.rect(0, 0, 3, 10))
            ],
            webPages: [a: [(web, Self.rect(2, 3, 4, 5))]]
        )

        // Then
        #expect(
            Self.ids(laid) == [1, 2, 5, 4] && Self.frame(laid[2]) == Self.rect(3, 4, 4, 5),
            "a page's web pages are laid just over it, where their elements are in it"
        )
    }

    @Test("a page's web pages take no pointer where the page takes none, and all of theirs where the page takes some")
    func webPagesInput() {
        // Given
        let (a, web) = (Page(2), Page(5))
        let webPages = [a: [(web, Self.rect(2, 3, 4, 5))]]

        // When
        let none = Self.laid([.page(a, rect: Self.rect(1, 1, 9, 9), input: [])], webPages: webPages)
        let some = Self.laid(
            [.page(a, rect: Self.rect(1, 1, 9, 9), input: [Self.rect(0, 0, 2, 2)])],
            webPages: webPages
        )

        // Then
        #expect(
            Self.input(none[1]) == [] && Self.input(some[1]) == nil,
            Comment(rawValue: "a page's web pages take no pointer where the page takes none, and all of theirs where "
                + "the page takes some")
        )
    }

    @Test("a page laid at an opacity is drawn so, its web pages with it, and one at 1 is laid as any")
    func opacity() {
        // Given
        let (a, frame, web) = (Page(2), Page(4), Page(5))

        // When
        let laid = Self.laid(
            [
                .page(a, rect: Self.rect(1, 1, 9, 9), opacity: 0.4),
                .page(frame, rect: Self.rect(0, 0, 3, 10), opacity: 1)
            ],
            webPages: [a: [(web, Self.rect(2, 3, 4, 5))]]
        )

        // Then
        #expect(
            laid.map(Self.opacity) == [0.4, 0.4, 1] && laid[2] == Self.page(frame, Self.rect(0, 0, 3, 10)),
            "a page laid at an opacity is drawn so, its web pages with it, and one at 1 is laid as any"
        )
    }

    @Test("a page laid at a scale is drawn so at its rect, its web pages with it, and one at 1 in place is laid as any")
    func scale() {
        // Given
        let (a, frame, web) = (Page(2), Page(4), Page(5))
        let half = StageModel.Scale(by: 0.5, x: 2, y: 3)

        // When
        let laid = Self.laid(
            [
                .page(a, rect: Self.rect(1, 1, 9, 9), scale: half),
                .page(frame, rect: Self.rect(0, 0, 3, 10), scale: StageModel.Scale(by: 1, x: 0, y: 0))
            ],
            webPages: [a: [(web, Self.rect(2, 3, 4, 5))]]
        )

        // Then
        #expect(
            laid.map(Self.scale) == [half, half, nil] && Self.frame(laid[0]) == Self.rect(1, 1, 9, 9),
            Comment(rawValue: "a page laid at a scale is drawn so at its rect, its web pages with it, and one at 1 in "
                + "place is laid as any")
        )
    }

    @Test("a page is cut to its clip, its corners rounded, and its web pages to that clip and the page's rect")
    func clip() {
        // Given
        let (a, web) = (Page(2), Page(5))
        let round = StageModel.Clip(rect: Self.rect(0, 0, 9, 9), cornerRadius: 4)

        // When
        let laid = Self.laid(
            [.page(a, rect: Self.rect(1, 1, 9, 9), clip: round)],
            webPages: [a: [(web, Self.rect(2, 3, 4, 5))]]
        )

        // Then
        #expect(
            laid == [
                Self.page(a, Self.rect(1, 1, 9, 9), clips: [round]),
                Self.page(web, Self.rect(3, 4, 4, 5), clips: [round, StageModel.Clip(rect: Self.rect(1, 1, 9, 9))])
            ],
            "a page is cut to its clip, its corners rounded, and its web pages to that clip and the page's rect"
        )
    }

    @Test("a material is laid at its place in the order, at its rect, its corners rounded, at its opacity")
    func material() {
        // Given
        let (backdrop, a) = (Page(1), Page(2))

        // When
        let laid = Self.laid([
            .page(backdrop, rect: Self.rect(0, 0, 10, 10)),
            .material(.menu, rect: Self.rect(2, 2, 4, 3), cornerRadius: 10, opacity: 1),
            .page(a, rect: Self.rect(0, 0, 10, 10)),
            .material(.popover, rect: Self.rect(1, 1, 2, 2), opacity: 0.4)
        ])

        // Then
        #expect(
            laid == [
                Self.page(backdrop, Self.rect(0, 0, 10, 10)),
                .material(.menu, frame: Self.rect(2, 2, 4, 3), cornerRadius: 10, opacity: 1),
                Self.page(a, Self.rect(0, 0, 10, 10)),
                .material(.popover, frame: Self.rect(1, 1, 2, 2), cornerRadius: 0, opacity: 0.4)
            ],
            "a material is laid at its place in the order, at its rect, its corners rounded, at its opacity"
        )
    }

    @Test("a page that closed is taken off")
    func closed() {
        // Given
        let (backdrop, b, c) = (Page(1), Page(3), Page(6))
        b.isClosed = true
        c.isClosed = true

        // When
        let laid = Self.laid([
            .page(backdrop, rect: Self.rect(0, 0, 10, 10)),
            .hidden(b),
            .page(c, rect: Self.rect(0, 0, 1, 1))
        ])

        // Then
        #expect(laid == [Self.page(backdrop, Self.rect(0, 0, 10, 10))], "a page that closed is taken off")
    }

    @Test("a press reaches the topmost page at its point, from that page")
    func topmost() {
        #expect(
            Self.reached(150, 170) == [22, 50, 70] && Self.reached(5, 6) == [21, 5, 6],
            "a press reaches the topmost page at its point, from that page"
        )
    }

    @Test("a press outside what a page takes reaches the page under it, through a material")
    func underInput() {
        #expect(
            Self.reached(150, 190) == [21, 150, 190],
            "a press outside what a page takes reaches the page under it, through a material"
        )
    }

    @Test("a press on a page's web page reaches the web page")
    func webPageReached() {
        #expect(Self.reached(120, 120) == [23, 10, 10], "a press on a page's web page reaches the web page")
    }

    @Test("a press in a rounded corner a page is cut by passes it")
    func roundedCorner() {
        #expect(
            Self.reached(398, 2) == [21, 398, 2] && Self.reached(350, 50) == [24, 50, 50],
            "a press in a rounded corner a page is cut by passes it"
        )
    }

    @Test("a press off every page reaches none")
    func offEvery() {
        #expect(Self.reached(500, 500) == nil, "a press off every page reaches none")
    }

    // MARK: - Private
    final class Page {
        let id: Int
        var isClosed = false

        init(_ id: Int) {
            self.id = id
        }
    }

    // The page a press reaches, as id, x and y, in the order: a page low, a material over it, a page high taking the
    // pointer in its top 80 with a web page in it, a page cut to a rounded clip, and a page hidden.
    private static func reached(_ x: Double, _ y: Double) -> [Double]? {
        let (low, high, shown, cut) = (Page(21), Page(22), Page(23), Page(24))
        let laid = laid(
            [
                .page(low, rect: rect(0, 0, 400, 300)),
                .material(.menu, rect: rect(0, 0, 400, 300)),
                .page(high, rect: rect(100, 100, 200, 100), input: [rect(0, 0, 200, 80)]),
                .page(
                    cut,
                    rect: rect(300, 0, 100, 100),
                    clip: StageModel.Clip(rect: rect(300, 0, 100, 100), cornerRadius: 20)
                ),
                .hidden(Page(25))
            ],
            webPages: [high: [(shown, rect(10, 10, 50, 50))]]
        )
        guard let found = StageModel.hit(laid, at: Point(x: x, y: y)) else { return nil }

        return [Double(found.page.id), found.at.x, found.at.y]
    }

    private static func laid(
        _ layers: [StageModel.Layer<Page>],
        webPages: [Page: [(Page, Rect)]] = [:]
    ) -> [StageModel.Laid<Page>] {
        StageModel.laid(
            layers,
            webPagesIn: { page in (webPages[page] ?? []).map { (page: $0.0, frame: $0.1) } },
            isClosed: \.isClosed
        )
    }

    private static func page(
        _ page: Page,
        _ frame: Rect,
        clips: [StageModel.Clip] = []
    ) -> StageModel.Laid<Page> {
        .page(page, frame: frame, clips: clips, input: nil, opacity: 1, scale: nil)
    }

    private static func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
        Rect(x: x, y: y, width: width, height: height)
    }

    private static func ids(_ laid: [StageModel.Laid<Page>]) -> [Int] {
        laid.compactMap {
            guard case let .page(page, _, _, _, _, _) = $0 else { return nil }
            return page.id
        }
    }

    private static func frame(_ laid: StageModel.Laid<Page>) -> Rect? {
        guard case let .page(_, frame, _, _, _, _) = laid else { return nil }
        return frame
    }

    private static func input(_ laid: StageModel.Laid<Page>) -> [Rect]? {
        guard case let .page(_, _, _, input, _, _) = laid else { return nil }
        return input
    }

    private static func opacity(_ laid: StageModel.Laid<Page>) -> Double? {
        guard case let .page(_, _, _, _, opacity, _) = laid else { return nil }
        return opacity
    }

    private static func scale(_ laid: StageModel.Laid<Page>) -> StageModel.Scale? {
        guard case let .page(_, _, _, _, _, scale) = laid else { return nil }
        return scale
    }
}

extension StageModelTests.Page: Hashable {
    static func == (lhs: StageModelTests.Page, rhs: StageModelTests.Page) -> Bool { lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}
