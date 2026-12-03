//
//  ModuleChannel.swift
//  DeckitWire
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The channels a module's process and the app speak on its connection, in envelopes. A failure's error is
// `{ message, kind }`, `kind` null where none was given.
public enum ModuleChannel {
    // The app asks the module to start, `{ id, data }`: its mod's id and data folder. The module answers
    // `{ methods }`, the path of each of its methods.
    public static let start = "start"
    // The app asks a method, `{ method, args }`: its path and its arguments. The module answers what it answers.
    public static let call = "call"
    // The app asks the module for its orderly end. The module answers null once it has ended what it made.
    public static let dispose = "dispose"
    // The module tells what it emits, `{ name, args }`.
    public static let emit = "emit"
    // The module asks of the window its mod's page is in, `{ member, args }`. The app answers what that answers.
    public static let page = "page"
}
