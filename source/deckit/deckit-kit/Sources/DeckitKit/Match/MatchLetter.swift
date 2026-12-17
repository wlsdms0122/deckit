//
//  MatchLetter.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// What kind of letter a text has at a place, for where its words start.
enum MatchLetter: Equatable {
    case han
    case lower
    case upper
    case digit
    case other

    // MARK: - Initializer
    init(_ letter: Unicode.Scalar) {
        switch letter {
        case _ where Hangul.isSyllable(letter) || Hangul.isJamo(letter): self = .han
        case "a"..."z": self = .lower
        case "A"..."Z": self = .upper
        case "0"..."9": self = .digit
        default: self = .other
        }
    }
}
