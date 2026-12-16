//
//  View+Read.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view read by a seat as a part of `role` (`button`, `textbox`, `checkbox`, `toolbar`, ...) named `name`, with
    // the state words `states` (`disabled`, `checked`, `focused`, ...) and a field's `value`, told as the page reader
    // tells a field's.
    public func read(role: String, name: String, states: [String] = [], value: String? = nil) -> some View {
        let told = value.map { [Self.valueState($0)] } ?? []
        return modifier(ReadModifier(role: role, name: name, states: states + told))
    }

    // MARK: - Private
    // `value "<text>"`, the text cut to 80 characters with its whole length after it where it was cut.
    private static func valueState(_ value: String) -> String {
        let most = 80
        guard value.count > most else { return "value \(Self.quoted(value))" }
        return "value \(Self.quoted(String(value.prefix(most)) + "\u{2026}")) (\(value.count))"
    }

    private static func quoted(_ text: String) -> String {
        let escaped = text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
        return "\"\(escaped)\""
    }
}
