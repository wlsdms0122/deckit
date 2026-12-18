//
//  WebTold.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Deck

// A tell a web page sent: its channel and body.
struct WebTold {
    // MARK: - Property
    let channel: String
    let body: JSONValue
}
