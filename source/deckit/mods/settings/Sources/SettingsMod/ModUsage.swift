//
//  ModUsage.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// What `deckit.mods.usage` found of a mod, as the web's row says it: a phrase for each place it has something in,
// joined by ` · `, or that nothing is stored.
struct ModUsage: Equatable {
    // MARK: - Property
    static let nothing = "Nothing stored"
    // What a layer keeps of a mod, by the layer's name, as a person reads it.
    private static let kept = ["shell": "window frames", "web": "site data and downloads"]

    let parts: [String]

    var text: String {
        parts.isEmpty ? Self.nothing : parts.joined(separator: " · ")
    }

    // MARK: - Initializer
    init(_ usage: Value?) {
        let data = Self.count(usage?.member("data"))
        let records = Self.count(usage?.member("records"))
        let values = Self.count(usage?.member("values"))
        let kept: [String] = if case let .array(names)? = usage?.member("kept") {
            names.compactMap(\.string).map { name in Self.kept[name] ?? name }
        } else {
            []
        }
        parts = [
            data.count > 0 || data.isHidden ? Self.files(data, noun: "data file") : "",
            records.count > 0 || records.isHidden ? Self.files(records, noun: "record") : "",
            values.count > 0 ? Self.files(ModUsageCount(count: values.count, isCapped: values.isCapped), noun: "value")
                : ""
        ].filter { !$0.isEmpty } + kept
    }

    // MARK: - Private
    private static func count(_ value: Value?) -> ModUsageCount {
        ModUsageCount(
            count: Int(value?.member("count")?.number ?? 0),
            isCapped: value?.member("capped") == .bool(true),
            isHidden: value?.member("hidden") == .bool(true)
        )
    }

    private static func files(_ files: ModUsageCount, noun: String) -> String {
        if files.count == 0, files.isHidden { return "hidden \(noun)s" }
        let nouns = files.count == 1 && !files.isCapped ? noun : noun + "s"
        return "\(files.count)\(files.isCapped ? "+" : "") \(nouns)\(files.isHidden ? " and hidden ones" : "")"
    }
}
