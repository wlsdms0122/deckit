//
//  WebKeeping.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Deck

// What the web engine keeps across runs, by key: the state's.
@MainActor
public protocol WebKeeping: AnyObject {
    func read(_ key: String) -> JSONValue?
    func write(_ key: String, _ value: JSONValue)
}
