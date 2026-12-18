//
//  ModSetting.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import DeckitKit

// A mod's setting as its row draws it, from its entry as declared and the value it reads as now, as the web's Mod
// Settings: its options are its `oneOf`, or for a string the faces its `choices` names; a number with no default may
// be left unset, stepping from the theme's number its `inherits` names.
struct ModSetting: Identifiable, Equatable {
    // MARK: - Property
    // The kit's lists an entry's `choices` can name.
    private static let lists: Set<String> = ["textFonts", "monospacedFonts"]
    // The most characters a setting's choices may have, all labels together, to be drawn side by side.
    private static let segmentedLength = 24

    // Its key.
    let id: String
    let label: String
    let hint: String
    let kind: ModSettingKind
    let options: [ModSettingOption]
    // What its control is set to: a value a listed face does not have draws as the default.
    let value: Value
    // Its default, none where it declares none.
    let defaultValue: Value?
    let minimum: Double?
    let maximum: Double?
    let step: Double
    let unit: String
    // The number a number left unset steps from.
    let inherited: Double

    // MARK: - Initializer
    // The setting of `entry` read as `value`; `families` are the faces installed, `textSize` the theme's.
    init(entry: Value, value: Value, families: [String], textSize: Double) {
        let type = entry.member("type")?.string ?? ""
        let key = entry.member("key")?.string ?? ""
        let choices = entry.member("choices")?.string ?? ""
        let isListed = type == "string" && Self.lists.contains(choices)
        let options = isListed
            ? families.map { family in ModSettingOption(value: .string(family), label: family) }
            : Self.options(entry.member("oneOf"))
        let length = options.reduce(0) { length, option in length + option.label.count }
        id = key
        label = entry.member("title")?.string ?? key
        hint = entry.member("description")?.string ?? ""
        self.options = options
        defaultValue = entry.member("default")
        minimum = entry.member("minimum")?.number
        maximum = entry.member("maximum")?.number
        step = entry.member("step")?.number ?? 1
        unit = entry.member("unit")?.string ?? ""
        inherited = entry.member("inherits")?.string == "textSize" ? textSize : minimum ?? 0
        kind = switch true {
        case type == "boolean": .toggle
        case !isListed && !options.isEmpty && options.count <= 4 && length <= Self.segmentedLength: .segmented
        case isListed || !options.isEmpty: .select
        case type == "number": .stepper
        default: .field
        }
        self.value = switch kind {
        case .toggle: .bool(value == .bool(true))
        case .select where isListed: options.contains { option in option.value == value }
            ? value
            : defaultValue ?? .null
        case .field: value.string.map(Value.string) ?? .string("")
        default: value
        }
    }

    // MARK: - Public
    // A number with no default may be left unset, which shows Default.
    var isUnsettable: Bool {
        kind == .stepper && defaultValue == nil
    }

    // MARK: - Private
    private static func options(_ oneOf: Value?) -> [ModSettingOption] {
        guard case let .array(choices)? = oneOf else { return [] }
        return choices.compactMap { choice in
            guard let value = choice.member("const") else { return nil }
            let label = choice.member("title")?.string ?? value.string ?? value.number.map { "\($0)" } ?? ""
            return ModSettingOption(value: value, label: label)
        }
    }
}
