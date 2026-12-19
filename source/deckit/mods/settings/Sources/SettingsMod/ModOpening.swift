//
//  ModOpening.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// Where a mod stands in the turn of a scheme it opens, as the web's opening chips: a scheme chosen to open outside the
// app is offered to no mod.
struct ModOpening: Identifiable, Equatable {
    // MARK: - Property
    // The scheme.
    let id: String
    let text: String
    // The scheme opens outside the app, so the mod is not offered it.
    let isOutside: Bool

    // MARK: - Public
    // The schemes of `schemes`, as `deckit/urls` `list()` answers them under `schemes`, whose mods hold `mod`, in their
    // order.
    static func openings(of mod: String, in schemes: Value?) -> [ModOpening] {
        guard case let .array(each)? = schemes else { return [] }
        return each.compactMap { scheme in
            guard let id = scheme.member("scheme")?.string else { return nil }
            let mods: [Value] = if case let .array(mods)? = scheme.member("mods") { mods } else { [] }
            guard let index = mods.firstIndex(where: { entry in entry.member("mod")?.member("id")?.string == mod })
            else { return nil }
            let isOutside = scheme.member("chosen")?.member("system") == .bool(true)
            let standing = isOutside ? "opens outside the app" : "offered \(Self.ordinal(index))"
            return ModOpening(id: id, text: "\(Self.schemeName(id)) · \(standing)", isOutside: isOutside)
        }
    }

    // A scheme as its card is titled.
    static func schemeName(_ scheme: String) -> String {
        scheme == "*" ? "Every other scheme" : "\(scheme):"
    }

    // MARK: - Private
    private static func ordinal(_ index: Int) -> String {
        index < 3 ? ["1st", "2nd", "3rd"][index] : "\(index + 1)th"
    }
}
