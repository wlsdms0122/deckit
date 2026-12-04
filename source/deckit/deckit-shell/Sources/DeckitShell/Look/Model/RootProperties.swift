//
//  RootProperties.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The custom properties a style's text sets on a page's root: each `--name: value` declaration of a top-level rule
// whose selectors include `:root`, the value trimmed, a later one winning. Other rules and at-rules are skipped.
struct RootProperties: Equatable {
    // MARK: - Property
    let values: [String: String]

    // MARK: - Initializer
    init(_ css: String) {
        let text = css.replacingOccurrences(of: #"/\*[\s\S]*?\*/"#, with: "", options: .regularExpression)
        var values: [String: String] = [:]
        var selector = ""
        var body = ""
        var depth = 0
        for character in text {
            switch (character, depth) {
            case ("{", 0):
                depth = 1
                body = ""

            case ("{", _):
                depth += 1

            case ("}", 1):
                depth = 0
                let selectors = selector.split(separator: ",").map { one in
                    one.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                if selectors.contains(":root") { values.merge(Self.declared(in: body)) { _, later in later } }
                selector = ""

            case ("}", _) where depth > 1:
                depth -= 1

            case (_, 0):
                selector.append(character)
                if character == ";" { selector = "" }

            case (_, 1):
                body.append(character)

            default:
                break
            }
        }
        self.values = values
    }

    // MARK: - Public
    // MARK: - Private
    // The custom properties declared in a rule's body.
    private static func declared(in body: String) -> [String: String] {
        var values: [String: String] = [:]
        for declaration in body.split(separator: ";") {
            guard let colon = declaration.firstIndex(of: ":") else { continue }
            let name = declaration[..<colon].trimmingCharacters(in: .whitespacesAndNewlines)
            let value = declaration[declaration.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines)
            guard name.hasPrefix("--"), !value.isEmpty else { continue }
            values[name] = value
        }

        return values
    }
}
