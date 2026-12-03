//
//  JSONValue+Data.swift
//  Deck
//
//  Created by JSilver on 11/7/26.
//

import Foundation

extension JSONValue {
    // MARK: - Property
    // MARK: - Initializer
    // The value the JSON text `data` writes, as `JSONReader` reads it. Data that is not one JSON value throws
    // `DecodingError.dataCorrupted`.
    package init(data: Data) throws {
        var reader = try JSONReader(data: data)
        self = try reader.read()
    }

    // MARK: - Public
    // MARK: - Private
}
