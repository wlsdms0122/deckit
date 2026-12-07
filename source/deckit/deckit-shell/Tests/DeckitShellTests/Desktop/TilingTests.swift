//
//  TilingTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Testing
import DeckitSystem
@testable import DeckitShell

// The desktop's tiles and motion, from cli/test/desktop.js's tilingChecks over the desktop: a desktop of 1200 by 800
// over a clock of its own, told the system asks for no reduced motion, each `#expect` one of its checks on the same
// inputs, named as it.
@Suite("Tiling")
@MainActor
struct TilingTests {
    // MARK: - Property
    final class Page: StagePage {
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
    }

    // A page as it is laid: its rect, opacity and scale.
    struct Laid: Equatable {
        let rect: Rect
        let opacity: Double
        let scale: StageModel.Scale?
    }

    private let stage = RecordingStage()
    private let clock = RecordingClock()
    private let desktop: Desktop
    private let page = Page()
    private let content = Page()
    private let zone = Layout.tiledIn(Rect(x: 0, y: 0, width: 1200, height: 800))

    // MARK: - Initializer
    init() {
        stage.size = Size(width: 1200, height: 800)
        desktop = Desktop(
            stage: stage,
            machine: RecordingMachine(),
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell"),
            clock: clock
        )
        desktop.reducedMotion = false
    }

    // MARK: - Test
    @Test("a window opens scaled from a little smaller about its middle and faded out")
    func opening() throws {
        // Given
        open()

        // When
        let opening = try #require(listed())
        let fading = try #require(frameLayer())
        let growing = try #require(fading.scale)
        let content = try #require(contentLayer())
        clock.run(400)

        // Then
        let middle = (x: (opening.x + 200) * growing.by + growing.x, y: (opening.y + 150) * growing.by + growing.y)
        #expect(
            fading.opacity < 0.5 && growing.by >= 0.96 && growing.by < 1 && content.scale == growing
                && content.rect == opening && abs(middle.x - (opening.x + 200)) < 0.1
                && abs(middle.y - (opening.y + 150)) < 0.1 && contentLayer()?.rect == listed()
                && frameLayer()?.opacity == 1 && frameLayer()?.scale == nil && contentLayer()?.scale == nil,
            Comment(
                rawValue: "a window opens scaled from a little smaller about its middle and faded out, laid whole at "
                    + "its frame, its content and frame alike, and is drawn as laid once its motion is over, while the "
                    + "list reads that frame at once"
            )
        )
    }

    @Test("a shell key tiles the key window, the restore key puts it back, and one minimized goes on drawn scaled")
    func keys() throws {
        // Given
        open()
        clock.run(400)
        let before = try #require(listed())
        let leftTile = Layout.tileOf(.left, area: zone)

        // When, then
        #expect(desktop.pressKey("tileLeft"))
        clock.run(40)
        let between = try #require(contentLayer()).rect
        let tiled = listed()
        clock.run(400)
        #expect(
            tiled == leftTile && between.x != before.x && between.x != leftTile.x && contentLayer()?.rect == leftTile,
            Comment(
                rawValue: "a shell key tiles the key window: the list has the tile at once, and its frame is drawn "
                    + "there by its motion"
            )
        )
        #expect(desktop.pressKey("restoreWindow"))
        clock.run(400)
        #expect(listed() == before, "the restore key puts a tiled window back at its frame")
        _ = desktop.pressKey("tileLeft")
        clock.run(400)
        desktop.minimize(1)
        clock.run(40)
        let going = try #require(frameLayer())
        let goingContent = try #require(contentLayer())
        clock.run(400)
        #expect(
            (going.scale?.by ?? 1) < 1 && goingContent.scale == going.scale && goingContent.rect == leftTile
                && frameLayer() == nil,
            Comment(
                rawValue: "a window minimized goes on drawn scaled about its middle, its content and frame alike, laid "
                    + "whole at its frame, until it is gone, then is laid no more"
            )
        )
    }

    @Test("a tiled window dragged away is back at its size before, and one dragged to a side shows the tile there")
    func dragging() throws {
        // Given
        open()
        clock.run(400)
        let before = try #require(listed())
        let leftTile = Layout.tileOf(.left, area: zone)
        let rightTile = Layout.tileOf(.right, area: zone)
        _ = desktop.pressKey("tileRight")
        clock.run(400)
        let tileWidth = try #require(listed()).width

        // When, then
        desktop.move(1, .began, by: Point(x: 0, y: 0), pressed: Point(x: 300, y: 20))
        desktop.move(1, .changed, by: Point(x: -50, y: 30))
        let pulled = try #require(listed())
        let grabbed = (300 * before.width / tileWidth).rounded()
        #expect(
            pulled.width == before.width && pulled.height == before.height
                && pulled.x + grabbed == rightTile.x + 300 - 50 && contentLayer()?.rect == pulled,
            Comment(
                rawValue: "a tiled window dragged away is back at its size before, under the pointer where it was "
                    + "grabbed, drawn there at once"
            )
        )
        let pointer = rightTile.x + 300
        desktop.move(1, .changed, by: Point(x: zone.x - pointer, y: 300))
        clock.run(400)
        let shown = markLayer()
        desktop.move(1, .changed, by: Point(x: zone.x - pointer + 200, y: 300))
        clock.run(400)
        let hidden = markLayer()
        desktop.move(1, .changed, by: Point(x: zone.x - pointer - 30, y: 300))
        desktop.move(1, .ended, by: Point(x: zone.x - pointer - 30, y: 300))
        clock.run(400)
        #expect(
            shown?.rect == leftTile && shown?.opacity == 1 && hidden == nil && markLayer() == nil
                && listed() == leftTile,
            Comment(
                rawValue: "a window dragged with the pointer at the tile area's left side shows the half it takes "
                    + "there, none away from it, and takes it as it is let go"
            )
        )
    }

    // MARK: - Private
    private func open() {
        desktop.open(
            1,
            mod: "a",
            name: "w1",
            page: page,
            size: Size(width: 400, height: 300),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(style: .unified),
            title: "",
            activates: true
        )
        desktop.setContent(1, content)
        desktop.press(1)
    }

    private func listed() -> Rect? {
        desktop.windowsNow().first?.frame
    }

    private func contentLayer() -> Laid? {
        layer { $0 === content }
    }

    private func frameLayer() -> Laid? {
        layer { $0 is WindowFrame }
    }

    private func markLayer() -> Laid? {
        layer { $0 is DropMark }
    }

    private func layer(_ matches: (any StagePage) -> Bool) -> Laid? {
        for layer in stage.laid {
            guard case let .page(page, rect, _, _, opacity, scale) = layer, matches(page) else { continue }
            return Laid(rect: rect, opacity: opacity, scale: scale)
        }
        return nil
    }
}
