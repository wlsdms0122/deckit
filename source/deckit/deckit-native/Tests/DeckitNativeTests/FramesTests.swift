//
//  FramesTests.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import IOSurface
import Testing
import DeckitWire
@testable import DeckitNative

@MainActor
@Suite
struct FramesTests {
    // MARK: - Test
    @Test("notes from a pid not the child's are dropped, the child's held")
    func takesTheChild() throws {
        // Given
        let sut = try #require(Frames(name: "deckit.frames.test.\(getpid()).\(UUID().uuidString)"))
        sut.child = getpid()
        let surface = try #require(IOSurfaceCreate([
            kIOSurfaceWidth: 4,
            kIOSurfaceHeight: 2,
            kIOSurfaceBytesPerElement: 4,
            kIOSurfacePixelFormat: 0x4247_5241
        ] as CFDictionary))
        let buffer = note(.buffer)
        let ready = note(.ready)

        // When
        sut.received(buffer, port: IOSurfaceCreateMachPort(surface), from: 1)
        sut.received(ready, port: mach_port_t(MACH_PORT_NULL), from: 1)
        let stranger = sut.surface(of: 3)
        sut.received(buffer, port: IOSurfaceCreateMachPort(surface), from: getpid())
        sut.received(ready, port: mach_port_t(MACH_PORT_NULL), from: 1)
        let strangerReady = sut.surface(of: 3)
        sut.received(ready, port: mach_port_t(MACH_PORT_NULL), from: getpid())
        sut.end()

        // Then
        #expect(stranger == nil)
        #expect(strangerReady == nil)
        #expect(sut.surface(of: 3).map(IOSurfaceGetID) == IOSurfaceGetID(surface))
    }

    // MARK: - Private
    private func note(_ kind: FrameNoteKind) -> FrameNote {
        FrameNote(kind: kind, surface: 3, generation: 1, index: 0, width: 4, height: 2, scale: 1)
    }
}
