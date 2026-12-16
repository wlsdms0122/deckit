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
// `onClosed` hears it once it closes, whoever closed it. With a carrier, a source draws its content, and the app is
// told the context it is shown by where it has one. `title`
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
    init(id: Int, title: String, content: WindowContent, handle: DeckitHandle, carrier: (any SurfaceCarrier)?) {
        self.id = id
        self.title = title
        self.handle = handle
        source = carrier.map { carrier in
            SurfaceSource(id: id, content: content, carrier: carrier) { [weak handle] key, count in
                let reading: JSONValue = .object(["key": .string(key), "count": .number(Double(count))])
                try? handle?.tell(Channels.ShellSurface.reading, ["id": .number(Double(id)), "reading": reading])
            }
        }
        if let context = source?.context {
            let shown: [JSONName: JSONValue] = [
                "id": .number(Double(id)),
                "carrier": .string(SurfaceLayers.carrier),
                "context": .number(Double(context))
            ]
            try? handle.tell(Channels.ShellSurface.show, shown)
        }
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

    // What the reader of its content answers `call`, one of a page reader's calls; nil where nothing reads it.
    func read(_ call: String) -> JSONValue? {
        guard let source, !isClosed else { return nil }
        return source.reading?.answer(call)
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
