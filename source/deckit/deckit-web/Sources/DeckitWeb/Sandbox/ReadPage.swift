//
//  ReadPage.swift
//  DeckitWeb
//
//  Created by JSilver on 12/5/26.
//

import Deck

// A page whose documents run the reader: what its reader answers a call with, nil where there is none or it closed.
@MainActor
public protocol ReadPage: AnyObject {
    var isClosed: Bool { get }
    func reader(_ call: String) async -> JSONValue?
}
