//
//  ConformanceHost.swift
//  ConformanceHost
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import DeckitShell

// The host app in the folder its first argument names, set up by the file DECKIT_CONFORMANCE_SETUP names, with the
// app's menu bar: never active, nothing of it on the person's screen.
@main
@MainActor
enum ConformanceHost {
    static func main() {
        guard CommandLine.arguments.count > 1,
            let file = ProcessInfo.processInfo.environment["DECKIT_CONFORMANCE_SETUP"],
            let data = FileManager.default.contents(atPath: file)
        else {
            let usage = "usage: DECKIT_CONFORMANCE_SETUP=<file> deckit-conformance-host <folder>\n"
            FileHandle.standardError.write(Data(usage.utf8))
            exit(2)
        }
        let setup: Setup
        do {
            setup = try JSONDecoder().decode(Setup.self, from: data)
        } catch {
            FileHandle.standardError.write(Data("the setup is not read: \(error)\n".utf8))
            exit(1)
        }
        NSApplication.shared.setActivationPolicy(.prohibited)
        NSApplication.shared.mainMenu = .menuBar()
        let host = Host(setup: setup, folder: URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory))
        host.start()
        NSApplication.shared.run()
    }
}
