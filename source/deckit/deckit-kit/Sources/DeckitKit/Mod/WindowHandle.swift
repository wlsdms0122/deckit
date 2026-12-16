//
//  WindowHandle.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import Deck
import DeckitWire

// A window the mod opened, by the id the app gave it: closed by the mod, by a person, or at the lifecycle's end.
// `onClosed` hears it once it closes, whoever closed it; `onSize` hears each size the app lays its surface at.
@MainActor
public final class WindowHandle {
    // MARK: - Property
    public let id: Int
    public private(set) var isClosed = false
    public var onClosed: (() -> Void)?
    public var onSize: (() -> Void)?
    // What the window shows, kept for the surface that draws it.
    let content: WindowContent
    private unowned let handle: DeckitHandle
    private let frames: SurfaceFrames?

    // MARK: - Initializer
    init(id: Int, content: WindowContent, handle: DeckitHandle, frames: SurfaceFrames?) {
        self.id = id
        self.content = content
        self.handle = handle
        self.frames = frames
    }

    // MARK: - Lifecycle
    // The app told it closed.
    func closed() {
        guard !isClosed else { return }
        isClosed = true
        frames?.forget(id)
        onClosed?()
    }

    // The app laid its surface at `width` by `height` points times `scale`.
    func sized(width: Double, height: Double, scale: Double) throws {
        guard let frames, !isClosed else { return log("surface \(id) sized with no carrier") }
        try frames.size(id, width: width, height: height, scale: scale)
        onSize?()
    }

    // MARK: - Public
    public func close() throws {
        guard !isClosed else { return }
        try handle.tell(Channels.ShellWindow.close, ["id": .number(Double(id))])
    }

    // Fills its surface's back buffer with `bytes`, repeated, as BGRA pixels, and sends it: false without a carrier or
    // a size, or while the app still uses that buffer.
    public func fill(_ bytes: [UInt8]) throws -> Bool {
        guard let frames, !isClosed else { return false }
        return try frames.fill(id, bytes)
    }
}
