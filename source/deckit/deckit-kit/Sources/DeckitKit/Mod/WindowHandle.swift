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
// `onClosed` hears it once it closes, whoever closed it. With a frames carrier, a source draws its content. `title`
// is the one the mod last gave it.
@MainActor
public final class WindowHandle {
    // MARK: - Property
    public let id: Int
    public private(set) var isClosed = false
    public private(set) var title: String
    public var onClosed: (() -> Void)?
    private unowned let handle: DeckitHandle
    private var source: SurfaceSource?

    // MARK: - Initializer
    init(id: Int, title: String, content: WindowContent, handle: DeckitHandle, frames: SurfaceFrames?) {
        self.id = id
        self.title = title
        self.handle = handle
        source = frames.map { SurfaceSource(id: id, content: content, frames: $0) }
    }

    // MARK: - Lifecycle
    // The app told it closed.
    func closed() {
        guard !isClosed else { return }
        isClosed = true
        source?.end()
        source = nil
        onClosed?()
    }

    // The app laid its surface at `width` by `height` points times `scale`.
    func sized(width: Double, height: Double, scale: Double) throws {
        guard let source, !isClosed else { return log("surface \(id) sized with no carrier") }
        try source.sized(width: width, height: height, scale: scale)
    }

    // An event of the pointer or keyboard the app put into its content: whether a key down was taken.
    func input(_ event: [JSONName: JSONValue]) -> Bool {
        guard let source, !isClosed else { return false }
        return source.input(event)
    }

    // MARK: - Public
    // Its title, as its bar shows it.
    public func setTitle(_ title: String) throws {
        guard !isClosed else { return }
        try handle.tell(Channels.ShellWindow.setTitle, ["id": .number(Double(id)), "title": .string(title)])
        self.title = title
    }

    public func close() throws {
        guard !isClosed else { return }
        try handle.tell(Channels.ShellWindow.close, ["id": .number(Double(id))])
    }
}
