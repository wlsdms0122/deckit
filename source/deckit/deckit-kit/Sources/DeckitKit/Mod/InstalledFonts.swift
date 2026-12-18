//
//  InstalledFonts.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Deck

// The families of faces the machine has, as `shell.fonts.installed` answers them, and those of them each letter of
// which is as wide as the next.
public struct InstalledFonts: Equatable, Sendable {
    // MARK: - Property
    public let families: [String]
    public let monospaced: [String]

    // MARK: - Initializer
    public init(families: [String], monospaced: [String]) {
        self.families = families
        self.monospaced = monospaced
    }

    // What the shell told, `{ families, monospaced }`: a member it left out is none.
    init(_ value: JSONValue) {
        let members: [JSONName: JSONValue] = if case let .object(members) = value { members } else { [:] }
        self.init(families: Self.names(members["families"]), monospaced: Self.names(members["monospaced"]))
    }

    // MARK: - Private
    private static func names(_ value: JSONValue?) -> [String] {
        guard case let .array(values)? = value else { return [] }
        return values.compactMap { value in
            guard case let .string(name) = value else { return nil }
            return name
        }
    }
}
