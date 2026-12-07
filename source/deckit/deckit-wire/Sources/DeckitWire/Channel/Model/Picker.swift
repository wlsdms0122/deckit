//
//  Picker.swift
//  DeckitWire
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// The permission guarding a call, chosen by the value of one field of its payload (or by a part of it): `by` names
// the permission for a value, and `otherwise` the one for any value `by` does not name, nil for none.
public struct Picker: Hashable, Sendable {
    public enum Part: String, Hashable, Sendable {
        // The scheme of the URL the value is, in lower case.
        case scheme
    }

    // MARK: - Property
    public let field: String
    public let part: Part?
    public let by: [String: String]
    public let otherwise: String?

    // MARK: - Initializer
    public init(field: String, part: Part? = nil, by: [String: String], otherwise: String?) {
        self.field = field
        self.part = part
        self.by = by
        self.otherwise = otherwise
    }

    // MARK: - Public
    // The id of the permission a call whose field holds `value` is guarded by, nil for none: `value` is nil where the
    // field holds no string.
    public func permission(of value: String?) -> String? {
        guard let picked = value.flatMap(read), let permission = by[picked] else { return otherwise }

        return permission
    }

    // MARK: - Private
    private func read(_ value: String) -> String? {
        switch part {
        case nil:
            value

        case .scheme:
            URL(string: value)?.scheme?.lowercased()
        }
    }
}
