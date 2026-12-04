//
//  AppFields.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// The manifest fields of a mod the shell reads for the apps (deckit-sdk/shell/mods/field.js), each read from `fields`,
// the fields the layers add by key, as far as it reads: what does not read is left out.
public enum AppFields {
    // The most an icon's file holds, in bytes.
    public static let iconBytes = 32768

    // An XML declaration, comment or doctype ahead of the root, then the root `<svg ...>`, its attributes captured.
    private static let root = try! NSRegularExpression(
        pattern: #"^(?:\s|<\?[\s\S]*?\?>|<!--[\s\S]*?-->|<!DOCTYPE[^>]*>)*<svg(?=[\s/>])([^>]*)>"#,
        options: [.caseInsensitive]
    )
    private static let viewBox = try! NSRegularExpression(pattern: #"\sviewBox\s*=\s*(?:"([^"]*)"|'([^']*)')"#)

    // Whether the mod is an app: its `activationPolicy` is any but "accessory", or left out.
    public static func isApp(_ fields: [JSONName: JSONValue]) -> Bool {
        fields["activationPolicy"] != .string("accessory")
    }

    // The path of the mod's icon file in its bundle, as a manifest writes a path, or nil.
    public static func iconPath(_ fields: [JSONName: JSONValue]) -> String? {
        guard case let .string(path)? = fields["icon"], !path.isEmpty else { return nil }

        return path
    }

    // The icon of `text`, the icon file's text, or nil for no file: that text where it is an SVG image the shell
    // draws, at most iconBytes, its root `<svg>` with a square `viewBox`; else "".
    public static func icon(_ text: String?) -> String {
        guard let text, text.utf8.count <= iconBytes else { return "" }
        let whole = NSRange(text.startIndex..., in: text)
        guard let found = root.firstMatch(in: text, range: whole), let attributes = Range(found.range(at: 1), in: text)
        else { return "" }
        let tag = String(text[attributes])
        guard let box = viewBox.firstMatch(in: tag, range: NSRange(tag.startIndex..., in: tag)) else { return "" }
        let quoted = [1, 2].compactMap { at in Range(box.range(at: at), in: tag) }.first.map { tag[$0] } ?? ""
        let numbers = quoted.split { $0.isWhitespace || $0 == "," }.map { part in Double(part) }
        guard numbers.count == 4, let width = numbers[2], let height = numbers[3], numbers.allSatisfy({ $0 != nil }),
            width.isFinite, width > 0, width == height
        else { return "" }

        return text
    }

    // The words the mod is found by beside its name: the strings of `keywords` that are not empty, in order.
    public static func keywords(_ fields: [JSONName: JSONValue]) -> [String] {
        guard case let .array(words)? = fields["keywords"] else { return [] }

        return words.compactMap { word in
            guard case let .string(text) = word, !text.isEmpty else { return nil }
            return text
        }
    }
}
