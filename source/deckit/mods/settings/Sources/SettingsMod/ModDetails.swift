//
//  ModDetails.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

// What a mod's row shows opened, as the web's details: what it adds, the permissions it asks for and where its files
// are.
struct ModDetails: Equatable {
    // MARK: - Property
    // The counted entries of what a manifest contributes, each by its interface, its word for one and for many.
    private static let counted = [
        ("deckit/commands", "command", "commands"),
        ("deckit/keys", "key", "keys"),
        ("deckit/configuration", "setting", "settings")
    ]

    // What its manifest declares and, while it runs, the styles it lays on pages, as the web's Contributes says them.
    let contributes: [String]
    let permissions: [ModPermission]
    // Its folder, the home folder said as `~`; empty where it has none.
    let location: String

    // MARK: - Initializer
    // The details of `manifest`, a `deckit.mods.list()` entry's `mod`, in `folder`, `summary` its live run's.
    init(manifest: Value?, folder: String?, summary: Value? = nil, home: String = NSHomeDirectory()) {
        contributes = Self.contributions(manifest, summary: summary)
        permissions = ModPermission.permissions(manifest?.member("permissions"))
        location = folder.map { folder in Self.tildified(folder, home: home) } ?? ""
    }

    // MARK: - Private
    private static func contributions(_ manifest: Value?, summary: Value?) -> [String] {
        let contributes = manifest?.member("contributes")
        var labels: [String] = []
        if Self.isSet(manifest?.member("fields")?.member("view")) { labels.append("view") }
        if Self.isSet(manifest?.member("background")) { labels.append("background") }
        for (named, one, many) in counted {
            guard case let .array(entries)? = contributes?.member(named), !entries.isEmpty else { continue }
            labels.append("\(entries.count) \(entries.count == 1 ? one : many)")
        }
        for entry in Self.items(contributes?.member("deckit/urls")) {
            let scheme = entry.member("scheme")?.string ?? ""
            let patterns: [String] = if case let .array(each)? = entry.member("patterns") {
                each.compactMap(\.string)
            } else {
                [scheme == "*" ? "*" : "\(scheme):*"]
            }
            labels += patterns.map { pattern in "opens \(Self.patternText(pattern)) links" }
        }
        if case let .object(provides)? = manifest?.member("provides") {
            labels += provides.keys.sorted().map { named in "provides \(named)" }
        }
        for target in Self.items(summary?.member("styles")).compactMap(\.string) {
            labels.append("styles \(target == "*" ? "every page" : target)")
        }
        return labels
    }

    private static func items(_ value: Value?) -> [Value] {
        guard case let .array(items)? = value else { return [] }
        return items
    }

    private static func isSet(_ value: Value?) -> Bool {
        guard let value else { return false }
        return value != .null && value != .bool(false)
    }

    // `*` every address, `<scheme>:*` every one of the scheme.
    private static func patternText(_ pattern: String) -> String {
        if pattern == "*" { return "every address" }
        let scheme = pattern.dropLast(2)
        return pattern.hasSuffix(":*") && !scheme.isEmpty && !scheme.contains(":") ? "\(scheme):" : pattern
    }

    private static func tildified(_ folder: String, home: String) -> String {
        guard !home.isEmpty, folder == home || folder.hasPrefix(home + "/") else { return folder }
        return "~" + folder.dropFirst(home.count)
    }
}
