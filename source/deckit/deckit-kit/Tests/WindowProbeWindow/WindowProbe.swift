//
//  WindowProbe.swift
//  WindowProbeWindow
//
//  Created by JSilver on 12/15/26.
//

import Foundation
import DeckitKit

// The window probe's module, which the test places in that mod's folder as native/Window: `found` answers whether
// the window the mod's page is shown in is found, that is the app answers it is not closed.
final class WindowProbe: NativeModule {
    // MARK: - Property
    override var methods: [String: Method] {
        [
            "found": { [context] _ in
                guard let closed = try? await context.page.isClosed() else { return .bool(false) }
                return .bool(!closed)
            }
        ]
    }

    // MARK: - Initializer
    required init(_ context: ModuleContext) {
        super.init(context)
    }

    // MARK: - Public

    // MARK: - Private
}
