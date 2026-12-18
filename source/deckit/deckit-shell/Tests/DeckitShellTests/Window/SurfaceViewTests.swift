//
//  SurfaceViewTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import IOSurface
import Deck
import DeckitWeb
import Testing
@testable import DeckitShell

@Suite("SurfaceView")
@MainActor
struct SurfaceViewTests {
    // MARK: - Test
    @Test("a surface view answers in its picture the IOSurface held for its id, shown on its layer")
    func picture() async throws {
        // Given
        let holder = HeldSurfaces()
        let sut = SurfaceView(id: 3, carrier: holder) { _, _ in }
        let surface = try #require(Self.surface(width: 4, height: 2, pixel: [0x20, 0x40, 0xC0, 0xFF]))

        // When
        holder.held[3] = surface
        holder.watchers[3]?()
        let picture = try #require(await sut.picture())
        let shown = (sut.view as? SurfaceLayerView)?.surfaceLayer.contents.map { $0 as AnyObject }

        // Then
        #expect(picture.width == 4 && picture.height == 2)
        #expect(Self.bytes(of: picture).prefix(4) == [0x20, 0x40, 0xC0, 0xFF])
        #expect(shown === surface)
    }

    @Test("a surface view closed drops what is held for its id and answers no picture")
    func closed() async throws {
        // Given
        let holder = HeldSurfaces()
        let sut = SurfaceView(id: 3, carrier: holder) { _, _ in }
        holder.held[3] = try #require(Self.surface(width: 4, height: 2, pixel: [0, 0, 0, 0xFF]))

        // When
        sut.close()
        let picture = await sut.picture()

        // Then
        #expect(holder.dropped == [3] && picture == nil && sut.isClosed)
    }

    @Test("a surface view numbers the pointer's buttons as a seat and the web do")
    func buttons() throws {
        // Given
        let types: [NSEvent.EventType] = [.leftMouseDown, .otherMouseDown, .rightMouseUp, .rightMouseDragged]

        // When
        let numbers = try types.map { type in
            let event = try #require(
                NSEvent.mouseEvent(
                    with: type,
                    location: .zero,
                    modifierFlags: [],
                    timestamp: 0,
                    windowNumber: 0,
                    context: nil,
                    eventNumber: 0,
                    clickCount: 1,
                    pressure: 1
                )
            )
            return SurfaceView.button(of: event)
        }

        // Then
        #expect(numbers == [0, 1, 2, 2])
    }

    @Test("files dropped on a surface view are kept as its dropped files and told its content as a drop")
    func dropTellsContent() async throws {
        // Given
        let surface = SurfaceView(id: 4, carrier: nil) { _, _ in }
        var heard: [JSONValue] = []
        surface.onInput = { told, _ in
            heard.append(told)
            return true
        }
        // When
        surface.drop(["/Users/one/a.txt", "/Users/one/b.png"], at: CGPoint(x: 12, y: 30))
        for _ in 0..<20 where heard.isEmpty { await Task.yield() }
        // Then
        #expect(surface.view.registeredDraggedTypes.contains(.fileURL))
        #expect(surface.droppedFiles == ["/Users/one/a.txt", "/Users/one/b.png"])
        let told = try #require(heard.first)
        #expect(told["type"] == .string("drop"))
        #expect(told["x"] == .number(12))
        #expect(told["y"] == .number(30))
        #expect(told["files"] == .array([.string("/Users/one/a.txt"), .string("/Users/one/b.png")]))
    }

    @Test("a drag of files over a surface view tells its content each point it moves to, then that it left")
    func dragTellsContent() async throws {
        // Given
        let surface = SurfaceView(id: 5, carrier: nil) { _, _ in }
        let other = SurfaceView(id: 6, carrier: nil) { _, _ in }
        var heard: [JSONValue] = []
        surface.onInput = { told, _ in
            heard.append(told)
            return true
        }
        // When
        surface.drag(at: CGPoint(x: 10, y: 20))
        surface.drag(at: CGPoint(x: 10, y: 20))
        surface.drag(at: CGPoint(x: 11, y: 20))
        surface.drag(at: nil)
        surface.drop(["/Users/one/a.txt"], at: CGPoint(x: 11, y: 20))
        other.drop(["/Users/one/b.txt"], at: .zero)
        for _ in 0..<20 where heard.count < 4 { await Task.yield() }
        // Then
        #expect(heard.compactMap { $0["type"] } == ["dragOver", "dragOver", "dragExit", "drop"].map(JSONValue.string))
        #expect(heard[1]["x"] == .number(11) && heard[1]["y"] == .number(20))
        #expect(surface.dropOrder > 0 && other.dropOrder > surface.dropOrder)
    }

    @Test("files held and dropped twice at one point of a surface view are told as two drags and two drops")
    func dragAgainAfterDrop() async throws {
        // Given
        let surface = SurfaceView(id: 7, carrier: nil) { _, _ in }
        var heard: [JSONValue] = []
        surface.onInput = { told, _ in
            heard.append(told)
            return true
        }
        let point = CGPoint(x: 20, y: 10)
        // When
        for _ in 0..<2 {
            surface.drag(at: point)
            surface.drop(["/Users/one/folder"], at: point)
        }
        for _ in 0..<20 where heard.count < 4 { await Task.yield() }
        // Then
        #expect(heard.compactMap { $0["type"] } == ["dragOver", "drop", "dragOver", "drop"].map(JSONValue.string))
        #expect(heard[3]["x"] == .number(20) && heard[3]["y"] == .number(10))
    }

    @Test("a press its content answers on a drag region moves the window by the drag from it, until let go")
    func dragsWindow() throws {
        // Given
        let sut = SurfaceView(id: 3, carrier: nil) { _, _ in }
        let view = sut.view
        view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        var moves: [PageMove] = []
        sut.onMove = { moves.append($0) }

        // When
        view.mouseDown(with: try Self.mouse(.leftMouseDown, x: 10, y: 50))
        view.mouseDragged(with: try Self.mouse(.leftMouseDragged, x: 20, y: 50))
        sut.drags()
        view.mouseDragged(with: try Self.mouse(.leftMouseDragged, x: 40, y: 30))
        view.mouseUp(with: try Self.mouse(.leftMouseUp, x: 45, y: 30))
        view.mouseDragged(with: try Self.mouse(.leftMouseDragged, x: 60, y: 30))
        sut.drags()

        // Then
        #expect(
            moves == [
                .began(pressed: CGPoint(x: 10, y: 50)),
                .changed(by: CGPoint(x: 30, y: 20)),
                .ended(by: CGPoint(x: 35, y: 20))
            ]
        )
    }

    @Test("a surface view takes the pointer only inside its input region, and all over it with none")
    func inputRegion() {
        // Given
        let sut = SurfaceView(id: 3, carrier: nil) { _, _ in }
        let holder = NSView(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        sut.view.frame = CGRect(x: 50, y: 50, width: 100, height: 100)
        holder.addSubview(sut.view)

        // When
        let everywhere = sut.view.hitTest(CGPoint(x: 140, y: 60))
        sut.inputRegion = [CGRect(x: 0, y: 0, width: 20, height: 20)]
        let outside = sut.view.hitTest(CGPoint(x: 140, y: 60))
        let inside = sut.view.hitTest(CGPoint(x: 60, y: 140))

        // Then
        #expect(everywhere === sut.view)
        #expect(outside == nil)
        #expect(inside === sut.view)
    }

    // MARK: - Private
    private static func mouse(_ type: NSEvent.EventType, x: Double, y: Double) throws -> NSEvent {
        try #require(
            NSEvent.mouseEvent(
                with: type,
                location: CGPoint(x: x, y: y),
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 1
            )
        )
    }

    // An IOSurface of BGRA pixels at `width` by `height`, each `pixel`.
    private static func surface(width: Int, height: Int, pixel: [UInt8]) -> IOSurfaceRef? {
        let properties: [CFString: Any] = [
            kIOSurfaceWidth: width,
            kIOSurfaceHeight: height,
            kIOSurfaceBytesPerElement: 4,
            kIOSurfacePixelFormat: 0x4247_5241
        ]
        guard let surface = IOSurfaceCreate(properties as CFDictionary) else { return nil }
        IOSurfaceLock(surface, [], nil)
        let base = IOSurfaceGetBaseAddress(surface)
        let stride = IOSurfaceGetBytesPerRow(surface)
        for line in 0..<height {
            for column in 0..<width {
                for (offset, byte) in pixel.enumerated() {
                    base.storeBytes(of: byte, toByteOffset: line * stride + column * 4 + offset, as: UInt8.self)
                }
            }
        }
        IOSurfaceUnlock(surface, [], nil)

        return surface
    }

    // The bytes of `image`'s first row.
    private static func bytes(of image: CGImage) -> [UInt8] {
        guard let data = image.dataProvider?.data as Data? else { return [] }
        return Array(data.prefix(image.bytesPerRow))
    }
}
