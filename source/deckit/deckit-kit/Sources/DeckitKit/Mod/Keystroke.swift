//
//  Keystroke.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import Deck

// A chord as the shell's keys carry it: a key's code, `KeyA` or `Escape`, and the modifiers held with it.
public struct Keystroke: Equatable, Sendable {
    // MARK: - Property
    public let code: String
    public let meta: Bool
    public let control: Bool
    public let alt: Bool
    public let shift: Bool

    // Whether no modifier is held with it.
    public var isBare: Bool {
        !meta && !control && !alt && !shift
    }

    // `{ code, meta, control, alt, shift }`, as a key's channel takes it.
    var value: JSONValue {
        .object([
            "code": .string(code),
            "meta": .bool(meta),
            "control": .bool(control),
            "alt": .bool(alt),
            "shift": .bool(shift)
        ])
    }

    // MARK: - Initializer
    public init(code: String, meta: Bool = false, control: Bool = false, alt: Bool = false, shift: Bool = false) {
        self.code = code
        self.meta = meta
        self.control = control
        self.alt = alt
        self.shift = shift
    }

    // A chord the shell told, or nil for a value with no code.
    init?(_ value: JSONValue?) {
        guard case let .object(members)? = value, case let .string(code)? = members["code"], !code.isEmpty else {
            return nil
        }
        self.init(
            code: code,
            meta: members["meta"] == .bool(true),
            control: members["control"] == .bool(true),
            alt: members["alt"] == .bool(true),
            shift: members["shift"] == .bool(true)
        )
    }
}
