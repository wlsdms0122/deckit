//
//  TOMLTable.swift
//  Deckit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// A table as TOML writes it: each key once, in the order its keys are written. Two tables are equal when they hold the
// same pairs, in whatever order.
public struct TOMLTable: Equatable, Sendable, Sequence, ExpressibleByDictionaryLiteral {
    // MARK: - Property
    // The keys in the order written.
    public private(set) var keys: [TOMLKey] = []
    private var values: [TOMLKey: TOMLValue] = [:]

    public var isEmpty: Bool { keys.isEmpty }

    // MARK: - Initializer
    public init() {}

    public init(dictionaryLiteral pairs: (TOMLKey, TOMLValue)...) {
        for (key, value) in pairs {
            self[key] = value
        }
    }

    // MARK: - Public
    // A key set anew goes after those there.
    public subscript(key: TOMLKey) -> TOMLValue? {
        get { values[key] }
        set {
            switch (values[key], newValue) {
            case (nil, _?):
                keys.append(key)

            case (_?, nil):
                keys.removeAll { written in written == key }

            default:
                break
            }
            values[key] = newValue
        }
    }

    public static func == (table: TOMLTable, other: TOMLTable) -> Bool {
        table.values == other.values
    }

    public func makeIterator() -> IndexingIterator<[(key: TOMLKey, value: TOMLValue)]> {
        keys.map { key in (key: key, value: values[key]!) }.makeIterator()
    }

    public func mapValues<T>(_ transform: (TOMLValue) throws -> T) rethrows -> [TOMLKey: T] {
        try values.mapValues(transform)
    }

    public func compactMapValues<T>(_ transform: (TOMLValue) throws -> T?) rethrows -> [TOMLKey: T] {
        try values.compactMapValues(transform)
    }

    // MARK: - Private
}
