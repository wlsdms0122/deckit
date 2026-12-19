//
//  WebNotice.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import Deck

// What the shell told of a page on one of its web channels, kept while the page's id is not answered yet.
struct WebNotice {
    // MARK: - Property
    let channel: String
    let body: JSONValue
}
