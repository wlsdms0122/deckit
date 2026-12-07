//
//  Clipboard.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// The machine's clipboard as text, as `clipboard`: each a request, refused as the app refuses it.
@MainActor
public final class Clipboard {
    // MARK: - Property
    private unowned let handle: DeckitHandle

    // MARK: - Initializer
    init(_ handle: DeckitHandle) {
        self.handle = handle
    }

    // MARK: - Public
    public func readText() async throws -> String {
        let text = try await handle.ask(Channels.DeckitClipboard.readText, [:])
        return if case let .string(text) = text { text } else { "" }
    }

    public func writeText(_ text: String) async throws {
        _ = try await handle.ask(Channels.DeckitClipboard.writeText, ["text": .string(text)])
    }

    // MARK: - Private
}
