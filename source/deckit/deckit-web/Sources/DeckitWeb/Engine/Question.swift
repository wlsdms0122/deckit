//
//  Question.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import DeckitSystem

// What a site asks the mod's page `embedder` showing the web page `tab`, and who waits for the answer.
@MainActor
struct Question {
    weak var embedder: (any Page)?
    let key: String
    let tab: Int
    var waiting: [CheckedContinuation<Bool, Never>]
}
