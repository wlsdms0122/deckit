//
//  ShellKey.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Deck

// One of the app's own keys as `shell.keys.list` answers it: its chord now, nil for none, and the one it has by
// default.
public struct ShellKey: Equatable, Sendable {
    // MARK: - Property
    public let id: String
    public let name: String
    public let defaultKeystroke: Keystroke?
    public let keystroke: Keystroke?

    // MARK: - Initializer
    public init(id: String, name: String, defaultKeystroke: Keystroke?, keystroke: Keystroke?) {
        self.id = id
        self.name = name
        self.defaultKeystroke = defaultKeystroke
        self.keystroke = keystroke
    }

    // A key the shell told, `{ id, name, defaultKeystroke, keystroke }`, or nil for a value with no id.
    init?(_ value: JSONValue) {
        guard case let .object(members) = value, case let .string(id)? = members["id"] else { return nil }
        let name: String = if case let .string(name)? = members["name"] { name } else { id }
        self.init(
            id: id,
            name: name,
            defaultKeystroke: Keystroke(members["defaultKeystroke"]),
            keystroke: Keystroke(members["keystroke"])
        )
    }
}
