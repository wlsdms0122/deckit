//
//  ModInstall.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The folders picked or dropped on the Mods section, as the web's `askAndInstall` takes them: the refused ones are
// told, one whose dependency is unmet is said in the notice over the list and left out, the others install once the
// person agrees to what they replace, ask for and depend on.
struct ModInstall: Equatable {
    // MARK: - Property
    static let chooseAgain = "Choose Another Folder…"
    static let note = "A mod reaches only what is listed here. Main Process is the exception: code there can do "
        + "whatever the app can, so install a mod that asks for it only if you trust where it came from."

    let refused: [ModInstallPlan]
    let unmet: [ModInstallPlan]
    let installing: [ModInstallPlan]

    // What is asked before they install, nil where nothing is asked.
    var question: ModInstallQuestion? {
        let asking = installing.filter(\.isAsking)
        let replacing = installing.filter(\.isReplacing)
        guard !asking.isEmpty || !replacing.isEmpty, let first = installing.first else { return nil }
        let isOne = installing.count == 1
        let verb = isOne && !replacing.isEmpty ? "Replace" : "Install"
        let message = replacing.isEmpty
            ? ""
            : "\(isOne ? "It" : "Installing them") replaces the installed "
                + "\(replacing.map(\.name).listText). What \(replacing.count == 1 ? "it" : "they") stored is kept."
        return ModInstallQuestion(
            title: isOne ? "\(verb) \(first.name)?" : "Install \(installing.count) mods?",
            message: message,
            asking: asking,
            confirm: verb
        )
    }

    // MARK: - Initializer
    init(_ picked: [ModInstallPlan]) {
        refused = picked.filter { plan in !plan.problem.isEmpty }
        let plans = picked.filter { plan in plan.problem.isEmpty }
        unmet = plans.filter(\.isUnmet)
        installing = plans.filter { plan in !plan.isUnmet }
    }

    // MARK: - Public
    // What each of `folders` would install, as `dryRun` answers it for the folder, in their order: each refused on
    // its own, so one refused leaves the others to install.
    @MainActor
    static func plans(_ folders: [String], dryRun: (String) async throws -> Value) async -> [ModInstallPlan] {
        var plans: [ModInstallPlan] = []
        for folder in folders {
            do {
                plans.append(ModInstallPlan(folder: folder, answer: try await dryRun(folder)))
            } catch {
                plans.append(ModInstallPlan(folder: folder, problem: error.localizedDescription))
            }
        }
        return plans
    }

    // The notice over the list of what the unmet ones need, each dependency named by `name`; empty where none is.
    func unmetText(_ name: (String) -> String) -> String {
        unmet.map { plan in
            let missing = plan.dependencies.filter { dependency in !dependency.isSatisfied }
            let named = missing.map { dependency in dependency.missing(name(dependency.id)) }
            return "Could not install \(plan.name): it needs \(named.listText). "
                + "Install \(missing.count == 1 ? "it" : "them") first."
        }
        .joined(separator: " ")
    }

    // The toast of the folders refused, in their words; empty where none is.
    func refusedText() -> String {
        refused.map { plan in
            plan.problem.hasPrefix("no manifest.toml in ")
                ? "\(plan.folderName) is not a mod folder: it has no manifest.toml."
                : "Could not install \(plan.folderName): \(plan.problem)"
        }
        .joined(separator: " ")
    }
}
