//
//  LoadFailure.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// How a web page's main frame last failed to load, before anything of the load was committed: the address and the kind
// the web engine tells (deckit-shell/web/engine/model/load-failure.js).
struct LoadFailure: Equatable {
    // MARK: - Property
    // The URL loading system's codes, by kind.
    private static let codes: [String: [Int]] = [
        "no-connection": [-1009, -1005, -1018, -1019, -1020],
        "host-not-found": [-1003, -1006],
        "refused": [-1004],
        "timed-out": [-1001]
    ]
    // A load stopped or replaced, and a certificate refused, which the web engine tells of in its own way: no failure.
    private static let none: Set<Int> = [-999, -1200, -1201, -1202, -1203, -1204, -1205, -1206]

    let url: String
    let kind: String

    var value: JSONValue {
        .object(["url": .string(url), "kind": .string(kind)])
    }

    // MARK: - Public
    // The kind of a load that failed with `code`, or nil for one that is no failure of the load.
    static func kind(of code: Int) -> String? {
        if none.contains(code) { return nil }
        return codes.first { _, list in list.contains(code) }?.key ?? "other"
    }
}
