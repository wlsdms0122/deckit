//
//  WindowProbe.swift
//  WindowProbeWindow
//
//  Created by JSilver on 12/15/26.
//

import Foundation
import DeckitKit

// The window probe's module, which the test places in that mod's folder as native/Window: `found` answers whether
// the window the mod's page is shown in is found, that is the app answers it is not closed; `version` answers what the
// file `version` beside its executable held as it started, empty where there is none.
final class WindowProbe: NativeModule {
    // MARK: - Property
    private let version = WindowProbe.versionBesideExecutable()

    override var methods: [String: Method] {
        [
            "found": { [context] _ in
                guard let closed = try? await context.page.isClosed() else { return .bool(false) }
                return .bool(!closed)
            },
            "version": { [version] _ in .string(version) }
        ]
    }

    // MARK: - Initializer
    required init(_ context: ModuleContext) {
        super.init(context)
    }

    // MARK: - Public

    // MARK: - Private
    private static func versionBesideExecutable() -> String {
        guard let executable = Bundle.main.executableURL else { return "" }
        let file = executable.deletingLastPathComponent().appending(path: "version")
        return (try? String(contentsOf: file, encoding: .utf8)) ?? ""
    }
}
