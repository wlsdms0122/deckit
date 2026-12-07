//
//  Value+Reading.swift
//  FileSystem
//
//  Created by JSilver on 12/7/26.
//

import DeckitKit

// What a method reads of the values the page hands it, none where a value is of another kind.
extension Value {
    // MARK: - Property
    var string: String? {
        guard case let .string(string) = self else { return nil }
        return string
    }

    var number: Double? {
        guard case let .number(number) = self else { return nil }
        return number
    }

    // MARK: - Public
    func member(_ name: String) -> Value? {
        guard case let .object(members) = self else { return nil }
        return members[name]
    }
}
