//
//  Page.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// A page deckit makes, where a mod runs or none does: it loads, is told what main tells and asks it (a message
// `{ channel, payload }`, or `{ channel, id, payload, timeout }` for a question), and closes. What it tells and asks,
// and how its document ends, its listener hears. A page is known by its object, never by what it says.
@MainActor
public protocol Page: AnyObject {
    var listener: (any PageListener)? { get set }
    // Whether its document is gone and not replaced: closed, or its process ended.
    var isGone: Bool { get }
    // Whether it runs the source its mod's main names, handed it as it loads, or code of its own.
    var runsSource: Bool { get }
    // Whether it lays its own content, a document it opens by name, or the shell makes the surface its windows show.
    var laysContent: Bool { get }
    // How its process is to send the pixels of its surfaces, told it in the answer to `load`; nil where it sends none.
    var carrier: JSONValue? { get }

    func load()
    func tell(_ message: JSONValue)
    func close()
}

extension Page {
    public var runsSource: Bool { true }
    public var laysContent: Bool { true }
    public var carrier: JSONValue? { nil }
}
