//
//  Instances.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// Forge's instances, each a folder under `$XDG_CONFIG_HOME/forge` (`~/.config/forge` without it). A daemon's token is
// kept in its instance's folder, `admin.token`, not in the mod's data folder: whatever runs forge for the person, this
// mod in any app among them, controls the daemons with it. A token the daemon refused is not sent again, until a daemon
// started from here writes another.
@MainActor
final class Instances {
    // MARK: - Property
    static let main = "default"

    let folder: URL
    private var refused: [String: String] = [:]

    // MARK: - Initializer
    init() {
        let configuration = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"].flatMap { $0.isEmpty ? nil : $0 }
        let base = configuration.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config")
        folder = base.appendingPathComponent("forge")
    }

    // MARK: - Public
    // The instance a method is for: none given is the main one.
    static func name(_ value: Value?) throws -> String {
        let name = value?.string.flatMap { $0.isEmpty ? nil : $0 } ?? main
        guard name.wholeMatch(of: Self.pattern) != nil else { throw ModuleError("bad instance name: \(name)") }
        return name
    }

    // The instances there are, the main one first and the others by name.
    func names() -> [String] {
        let entries = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey]
        )) ?? []
        let found = entries
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .map(\.lastPathComponent)
            .filter { $0 != Self.main && $0.wholeMatch(of: Self.pattern) != nil }
        return [Self.main] + found.sorted()
    }

    func home(_ instance: String) -> URL {
        folder.appendingPathComponent(instance)
    }

    func log(_ instance: String) -> URL {
        home(instance).appendingPathComponent("log").appendingPathComponent("proc.log")
    }

    func token(_ instance: String) -> String? {
        guard let data = FileManager.default.contents(atPath: tokenFile(instance).path) else { return nil }
        let token = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return token.isEmpty || token == refused[instance] ? nil : token
    }

    func keep(_ token: String, for instance: String) throws {
        let file = tokenFile(instance)
        do {
            try FileManager.default.createDirectory(at: home(instance), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            try Data((token + "\n").utf8).write(to: file)
        } catch {
            throw ModuleError(
                "forge is up, but its token could not be kept, so it cannot be controlled from here: "
                    + error.localizedDescription
            )
        }
        refused[instance] = nil
    }

    func refuse(_ token: String, for instance: String) {
        refused[instance] = token
    }

    func drop(_ instance: String) {
        try? FileManager.default.removeItem(at: tokenFile(instance))
    }

    // MARK: - Private
    private static let pattern = #/[a-zA-Z0-9][a-zA-Z0-9_-]*/#

    private func tokenFile(_ instance: String) -> URL {
        home(instance).appendingPathComponent("admin.token")
    }
}
