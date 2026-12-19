//
//  ModDependency.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// A mod that a mod to install depends on, as the web's dependency list draws it: its id, its requirement, and the
// version installed, unmet where the requirement does not take it.
struct ModDependency: Identifiable, Equatable {
    // MARK: - Property
    let id: String
    let requirement: String
    // The version installed; nil where it is not installed.
    let installed: String?
    let isSatisfied: Bool

    // What is installed of it, as its row says it.
    var state: String {
        installed.map { version in "\(version) installed" } ?? "Not installed"
    }

    // MARK: - Public
    // The dependencies of `list` as a dry run of `install` answers them, `[{ id, requirement, installed, satisfied }]`;
    // an entry with no id is left out.
    static func dependencies(_ list: Value?) -> [ModDependency] {
        guard case let .array(each)? = list else { return [] }
        return each.compactMap { dependency in
            guard let id = dependency.member("id")?.string else { return nil }
            let satisfied = dependency.member("satisfied")
            return ModDependency(
                id: id,
                requirement: dependency.member("requirement")?.string ?? "",
                installed: dependency.member("installed")?.string,
                isSatisfied: satisfied == .bool(true)
            )
        }
    }

    // What is missing of it, named by `name`, as the notice over the list says it.
    func missing(_ name: String) -> String {
        let shown = "\(name) \(requirement)".trimmingCharacters(in: .whitespaces)
        return installed.map { version in "\(shown) (\(version) is installed)" } ?? "\(shown) (not installed)"
    }
}
