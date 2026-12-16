//
//  SurfaceFrames.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import IOSurface
import QuartzCore
import Deck
import DeckitMach
import DeckitWire

// The process's end of the `frames` carrier: a send right to the port the answer to `load` named. Each size of a
// surface makes a new generation of two IOSurfaces at its size times its scale, each handed to the app once as a Mach
// port. A frame goes into the buffer not sent last, never while the app still uses one it was told ready, and a note
// tells the app it is ready.
@MainActor
final class SurfaceFrames: SurfaceCarrier {
    // MARK: - Property
    private static let pixelFormat = 0x4247_5241
    private static let timeout: Int32 = 1000

    private let port: mach_port_t
    private var surfaces: [Int: SurfaceBuffers] = [:]

    // MARK: - Initializer
    // Nil for another carrier, or a port that is not found; the port of a `layer` carrier is taken where its classes
    // are not.
    init?(_ carrier: JSONValue) {
        guard case let .object(members) = carrier, let name = members["name"],
            [.string(FrameNote.carrier), .string(SurfaceLayers.carrier)].contains(name),
            case let .string(name)? = members["port"]
        else { return nil }
        var port = mach_port_t(MACH_PORT_NULL)
        guard deckit_mach_look_up(name, &port) == KERN_SUCCESS else { return nil }
        self.port = port
    }

    deinit {
        deckit_mach_release(port)
    }

    // MARK: - Public
    // The app is told no context: it shows the buffers.
    func show(_ id: Int, _ layer: CALayer) -> UInt32? { nil }

    // A new generation for the surface `id` at `width` by `height` points times `scale`, unless that is its size now.
    func size(_ id: Int, width: Double, height: Double, scale: Double) throws {
        let pixelWidth = max(1, Int((width * scale).rounded()))
        let pixelHeight = max(1, Int((height * scale).rounded()))
        let current = surfaces[id]
        if let current, current.width == pixelWidth, current.height == pixelHeight, current.scale == scale { return }
        let properties: [CFString: Any] = [
            kIOSurfaceWidth: pixelWidth,
            kIOSurfaceHeight: pixelHeight,
            kIOSurfaceBytesPerElement: 4,
            kIOSurfacePixelFormat: Self.pixelFormat
        ]
        let buffers = try (0..<2).map { _ in
            guard let buffer = IOSurfaceCreate(properties as CFDictionary) else {
                throw DeckitError("no surface of \(pixelWidth) by \(pixelHeight) pixels")
            }
            return buffer
        }
        let made = SurfaceBuffers(
            generation: (current?.generation ?? 0) + 1,
            width: pixelWidth,
            height: pixelHeight,
            scale: scale,
            buffers: buffers
        )
        surfaces[id] = made
        for (index, buffer) in buffers.enumerated() {
            try send(.buffer, of: id, made, index: index, port: IOSurfaceCreateMachPort(buffer))
        }
    }

    // Renders `layer`, flipped, into the buffer of the surface `id` not sent last at its scale, and tells it ready:
    // false before a size, or while the app still uses that buffer, told ready before.
    func render(_ id: Int, _ layer: CALayer) throws -> Bool {
        guard var current = surfaces[id] else { return false }
        let index = current.sent == 0 ? 1 : 0
        let buffer = current.buffers[index]
        guard !current.readied.contains(index) || !IOSurfaceIsInUse(buffer) else { return false }
        IOSurfaceLock(buffer, [], nil)
        defer { IOSurfaceUnlock(buffer, [], nil) }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: IOSurfaceGetBaseAddress(buffer),
                width: current.width,
                height: current.height,
                bitsPerComponent: 8,
                bytesPerRow: IOSurfaceGetBytesPerRow(buffer),
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            )
        else { return false }
        context.clear(CGRect(x: 0, y: 0, width: current.width, height: current.height))
        context.translateBy(x: 0, y: CGFloat(current.height))
        context.scaleBy(x: current.scale, y: -current.scale)
        layer.render(in: context)
        try send(.ready, of: id, current, index: index, port: mach_port_t(MACH_PORT_NULL))
        current.sent = index
        current.readied.insert(index)
        surfaces[id] = current

        return true
    }

    func forget(_ id: Int) {
        surfaces[id] = nil
    }

    // MARK: - Private
    private func send(
        _ kind: FrameNoteKind,
        of id: Int,
        _ buffers: SurfaceBuffers,
        index: Int,
        port: mach_port_t
    ) throws {
        let note = FrameNote(
            kind: kind,
            surface: id,
            generation: buffers.generation,
            index: index,
            width: buffers.width,
            height: buffers.height,
            scale: buffers.scale
        )
        let result = note.words.withUnsafeBufferPointer { words in
            deckit_mach_send(self.port, port, words.baseAddress, Self.timeout)
        }
        guard result == KERN_SUCCESS else {
            deckit_mach_release(port)
            throw DeckitError("the \(kind) note of surface \(id) was not sent: \(result)")
        }
    }
}
