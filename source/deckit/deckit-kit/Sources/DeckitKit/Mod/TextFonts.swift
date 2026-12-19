//
//  TextFonts.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Deck

// The face and size the person chose for the app's text, nil where they chose none, as `shell.fonts.set` takes and
// answers them.
public struct TextFonts: Equatable, Sendable {
    // MARK: - Property
    public let text: String?
    public let size: Double?

    // `{ text, size }`, a member left out where it is nil.
    var value: [JSONName: JSONValue] {
        var members: [JSONName: JSONValue] = [:]
        if let text { members["text"] = .string(text) }
        if let size { members["size"] = .number(size) }
        return members
    }

    // MARK: - Initializer
    public init(text: String? = nil, size: Double? = nil) {
        self.text = text
        self.size = size
    }

    // What the shell kept, `{ text, size }`.
    init(_ value: JSONValue) {
        let members: [JSONName: JSONValue] = if case let .object(members) = value { members } else { [:] }
        let text: String? = if case let .string(text)? = members["text"] { text } else { nil }
        let size: Double? = if case let .number(size)? = members["size"] { size } else { nil }
        self.init(text: text, size: size)
    }
}
