//
//  SurfaceViewTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import IOSurface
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

    // MARK: - Private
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
