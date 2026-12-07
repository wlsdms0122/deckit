//
//  Array+Argument.swift
//  FileSystem
//
//  Created by JSilver on 12/7/26.
//

import DeckitKit

// The arguments a method is handed, none past their end.
extension Array where Element == Value {
    // MARK: - Public
    subscript(safe index: Int) -> Value? {
        indices.contains(index) ? self[index] : nil
    }
}
