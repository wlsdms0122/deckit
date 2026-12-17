//
//  ShellHandle.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import Deck

// `shell`, what a native mod's attach is handed where the app stacks the shell over deckit: its windows and seats.
@MainActor
public final class ShellHandle {
    // MARK: - Property
    public let windows: ShellWindows
    public let seats: ShellSeats

    // MARK: - Initializer
    init(_ handle: DeckitHandle, carrier: (any SurfaceCarrier)?) {
        windows = ShellWindows(handle, carrier: carrier)
        seats = ShellSeats(handle)
    }

    // MARK: - Lifecycle
    func heard(_ channel: String, _ body: JSONValue) {
        windows.heard(channel, body)
    }

    func asked(_ channel: String, _ body: JSONValue) -> JSONValue? {
        windows.asked(channel, body) ?? seats.asked(channel, body)
    }

    // What it opened, closed as the lifecycle ends.
    func end() {
        windows.closeAll()
        seats.end()
    }
}
