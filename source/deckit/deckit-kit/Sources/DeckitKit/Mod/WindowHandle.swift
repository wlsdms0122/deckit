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
// `onClosed` hears it once it closes, whoever closed it.
@MainActor
public final class WindowHandle {
    // MARK: - Property
    public let id: Int
    public private(set) var isClosed = false
    public var onClosed: (() -> Void)?
    // What the window shows, kept for the surface that draws it.
    let content: WindowContent
    private unowned let handle: DeckitHandle

    // MARK: - Initializer
    init(id: Int, content: WindowContent, handle: DeckitHandle) {
        self.id = id
        self.content = content
        self.handle = handle
    }

    // MARK: - Lifecycle
    // The app told it closed.
    func closed() {
        guard !isClosed else { return }
        isClosed = true
        onClosed?()
    }

    // MARK: - Public
    public func close() throws {
        guard !isClosed else { return }
        try handle.tell(Channels.ShellWindow.close, ["id": .number(Double(id))])
    }
}
