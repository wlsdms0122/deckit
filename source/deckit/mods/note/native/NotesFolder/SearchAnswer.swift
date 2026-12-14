//
//  SearchAnswer.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import DeckitKit

// `partial`: more notes were there than were read, or more hits than are given.
struct SearchAnswer: Sendable {
    // MARK: - Property
    let hits: [SearchHit]
    let partial: Bool

    var value: Value {
        .object(["hits": .array(hits.map(\.value)), "partial": .bool(partial)])
    }
}
