//
//  ModSetting.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import DeckitKit

// A mod's setting as its row draws it, from its entry as declared and the value it reads as now, as the web's Mod
// Settings: its options are its `oneOf`, or for a string Default and the faces its `choices` names; a number with no
// default may be left unset, stepping from the theme's number its `inherits` names. A button a mod sets by
// `settings/buttons` is one too, whose value is what the mod's `run` is given.
struct ModSetting: Identifiable, Equatable {
    // MARK: - Property
    // The kit's lists an entry's `choices` can name.
    private static let lists: Set<String> = ["textFonts", "monospacedFonts"]
    // The option of a listed face that leaves the face to the theme.
    private static let defaultFace = ModSettingOption(value: .string("default"), label: "Default")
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
    // The key of the setting a button follows; empty for a setting.
    let after: String

    // MARK: - Initializer
    // The setting of `entry` read as `value`; `fonts` are the faces installed, `textSize` the theme's.
    init(entry: Value, value: Value, fonts: InstalledFonts, textSize: Double) {
        let type = entry.member("type")?.string ?? ""
        let key = entry.member("key")?.string ?? ""
        let choices = entry.member("choices")?.string ?? ""
        let isListed = type == "string" && Self.lists.contains(choices)
        let options = isListed
            ? [Self.defaultFace] + (choices == "monospacedFonts" ? fonts.monospaced : fonts.families).map { family in
                ModSettingOption(value: .string(family), label: family)
            }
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
        after = ""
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

    // The `index`th button `given` of a mod, `{ button, hint, after, value }`; none with no label or no value to run.
    init?(button given: Value, at index: Int) {
        guard let button = given.member("button")?.string, !button.isEmpty else { return nil }
        guard let runs = given.member("value"), runs != .null else { return nil }
        id = "action\u{0}\(index)"
        label = button
        hint = given.member("hint")?.string ?? ""
        kind = .button
        options = []
        value = runs
        defaultValue = nil
        minimum = nil
        maximum = nil
        step = 1
        unit = ""
        inherited = 0
        after = given.member("after")?.string ?? ""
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
