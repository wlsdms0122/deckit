//
//  ForgePlace.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// Where the mod's settings say forge is, `{ forge, forgeConfig }`: a command left empty is `forge` on the login shell's
// PATH, and `~` at the start of a path is the home folder. Places that do not hold say the problem.
enum ForgePlace: Equatable {
    case served(command: String, configuration: String?)
    case problem(String)

    // MARK: - Initializer
    init(_ places: Value) {
        do {
            self = .served(
                command: try Self.command(places.member("forge")),
                configuration: try Self.configuration(places.member("forgeConfig"))
            )
        } catch let error as ModuleError {
            self = .problem(error.message)
        } catch {
            self = .problem(error.localizedDescription)
        }
    }

    // MARK: - Private
    private static func command(_ value: Value?) throws -> String {
        let given = expanded(value)
        guard !given.isEmpty else { return "forge" }
        guard given.contains("/") else { return given }
        guard given.hasPrefix("/") else {
            throw ModuleError("the forge command is not a name or a full path: \(value?.string ?? "")")
        }
        return URL(fileURLWithPath: given).standardized.path
    }

    private static func configuration(_ value: Value?) throws -> String? {
        let given = expanded(value)
        guard !given.isEmpty else { return nil }
        guard given.hasPrefix("/") else {
            throw ModuleError("forge's configuration is not a full path: \(value?.string ?? "")")
        }
        return URL(fileURLWithPath: given).standardized.path
    }

    private static func expanded(_ value: Value?) -> String {
        let given = (value?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard given == "~" || given.hasPrefix("~/") else { return given }
        return NSHomeDirectory() + given.dropFirst()
    }
}
