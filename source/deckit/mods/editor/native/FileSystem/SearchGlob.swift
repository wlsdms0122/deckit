//
//  SearchGlob.swift
//  FileSystem
//
//  Created by JSilver on 12/7/26.
//

import Foundation
import DeckitKit

// A glob of a search's include or exclude field, matched against a path inside the searched folder. Of the field, a
// plain name matches anywhere, a path with a slash from the top, and anything with * ? [ { is a glob as written.
struct SearchGlob {
    // MARK: - Property
    private static let special = Set(".*+?^${}()|[]\\/")

    private let expression: NSRegularExpression

    // MARK: - Initializer
    private init(_ glob: String) throws {
        let source = "^" + Self.source(Array(glob)) + "$"
        do {
            expression = try NSRegularExpression(pattern: source)
        } catch {
            throw ModuleError("Invalid regular expression: /\(source)/")
        }
    }

    // MARK: - Public
    static func globs(_ field: String) throws -> [SearchGlob] {
        try field.split(separator: ",", omittingEmptySubsequences: false)
            .map { part in
                var part = part.trimmingCharacters(in: .whitespacesAndNewlines)
                if part.hasPrefix("./") {
                    part.removeFirst(2)
                }
                while part.hasSuffix("/") {
                    part.removeLast()
                }
                return part
            }
            .filter { !$0.isEmpty }
            .flatMap { part -> [String] in
                if part.contains(where: { "*?[{".contains($0) }) {
                    return [part.contains("/") ? part : "**/\(part)"]
                }
                return part.contains("/") ? [part, "\(part)/**"] : ["**/\(part)", "**/\(part)/**"]
            }
            .map { try SearchGlob($0) }
    }

    func matches(_ path: String) -> Bool {
        expression.firstMatch(in: path, range: NSRange(location: 0, length: (path as NSString).length)) != nil
    }

    // MARK: - Private
    // A character at a time, so an escaped character is itself and no rule's output is read by the next.
    private static func source(_ glob: [Character]) -> String {
        var source = ""
        var index = 0
        while index < glob.count {
            let character = glob[index]
            if character == "\\", index + 1 < glob.count {
                index += 1
                source += escaped(glob[index])
            } else if character == "*", index + 1 < glob.count, glob[index + 1] == "*" {
                if index + 2 < glob.count, glob[index + 2] == "/" {
                    source += "(?:.*/)?"
                    index += 2
                } else {
                    source += ".*"
                    index += 1
                }
            } else if character == "*" {
                source += "[^/]*"
            } else if character == "?" {
                source += "[^/]"
            } else if character == "[" {
                guard let close = glob[(index + 1)...].firstIndex(of: "]") else {
                    source += "\\["
                    index += 1
                    continue
                }
                var inner = String(glob[(index + 1)..<close])
                if inner.hasPrefix("!") {
                    inner = "^" + inner.dropFirst()
                }
                source += "[" + inner + "]"
                index = close
            } else if character == "{" {
                guard let close = glob[(index + 1)...].firstIndex(of: "}") else {
                    source += "\\{"
                    index += 1
                    continue
                }
                let choices = String(glob[(index + 1)..<close])
                    .split(separator: ",", omittingEmptySubsequences: false)
                    .map { Self.source(Array($0)) }
                source += "(?:" + choices.joined(separator: "|") + ")"
                index = close
            } else {
                source += escaped(character)
            }
            index += 1
        }
        return source
    }

    private static func escaped(_ character: Character) -> String {
        special.contains(character) ? "\\\(character)" : String(character)
    }
}
