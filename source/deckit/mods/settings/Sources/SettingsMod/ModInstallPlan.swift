//
//  ModInstallPlan.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// What a folder picked or dropped would install, as a dry run of `install` answers it, or why it is refused.
struct ModInstallPlan: Identifiable, Equatable {
    // MARK: - Property
    let folder: String
    let name: String
    let version: String
    let dependencies: [ModDependency]
    let permissions: [ModPermission]
    // It asks to run in the background.
    let isBackground: Bool
    // It takes the place of an installed mod.
    let isReplacing: Bool
    // Why the folder is refused; empty where it installs.
    let problem: String

    var id: String { folder }

    // The mod's name and version, as the web's `nameAndVersion`.
    var nameAndVersion: String {
        "\(name) \(version)".trimmingCharacters(in: .whitespaces)
    }

    // Its folder's last part, as a refusal names it.
    var folderName: String {
        folder.split(separator: "/").last.map(String.init) ?? folder
    }

    var isUnmet: Bool {
        dependencies.contains { dependency in !dependency.isSatisfied }
    }

    // It is asked about before it installs.
    var isAsking: Bool {
        !permissions.isEmpty || isBackground || !dependencies.isEmpty
    }

    // MARK: - Initializer
    // The plan of `folder` from `answer`, what a dry run answered: the manifest's members with `replaces`.
    init(folder: String, answer: Value?) {
        self.folder = folder
        name = answer?.member("name")?.string ?? answer?.member("id")?.string ?? ""
        version = answer?.member("version")?.string ?? ""
        dependencies = ModDependency.dependencies(answer?.member("dependencies"))
        permissions = ModPermission.permissions(answer?.member("permissions"))
        isBackground = answer?.member("background") == .bool(true)
        isReplacing = answer?.member("replaces") == .bool(true)
        problem = ""
    }

    // The folder `folder` refused for `problem`.
    init(folder: String, problem: String) {
        self.folder = folder
        name = ""
        version = ""
        dependencies = []
        permissions = []
        isBackground = false
        isReplacing = false
        self.problem = problem
    }
}
