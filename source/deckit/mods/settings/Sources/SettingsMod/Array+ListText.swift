//
//  Array+ListText.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

extension Array where Element == String {
    // MARK: - Public
    // The items as `A, B and C`, as the web's `listText`.
    var listText: String {
        guard count > 1, let last else { return first ?? "" }
        return dropLast().joined(separator: ", ") + " and " + last
    }
}
