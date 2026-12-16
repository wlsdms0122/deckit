//
//  AppAbout.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import DeckitSystem

// The app, its name and version, and the engine it runs on as the Electron app names its own.
@MainActor
final class AppAbout: MachineApp {
    // MARK: - Property
    let app: (name: String, version: String)
    let engines: [Engine]
    private let instance: AppInstance

    // MARK: - Initializer
    init(app: (name: String, version: String), instance: AppInstance) {
        self.app = app
        self.instance = instance
        let version = Bundle(path: "/Applications/Safari.app")?
            .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        engines = [Engine(key: "webkit", name: "WebKit", version: version ?? "")]
    }

    // MARK: - Public
    func restart() {
        instance.restart()
    }
}
