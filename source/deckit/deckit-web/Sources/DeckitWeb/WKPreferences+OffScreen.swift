//
//  WKPreferences+OffScreen.swift
//  DeckitWeb
//
//  Created by JSilver on 12/9/26.
//

import WebKit

extension WKPreferences {
    // MARK: - Public
    // WebKit's settings that keep a page's timers and process at full speed while it is not seen, where it has them.
    func runOffScreen() {
        inactiveSchedulingPolicy = .none
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        for name in ["_setHiddenPageDOMTimerThrottlingEnabled:", "_setPageVisibilityBasedProcessSuppressionEnabled:"] {
            let selector = NSSelectorFromString(name)
            guard responds(to: selector) else { continue }
            unsafeBitCast(method(for: selector), to: Setter.self)(self, selector, false)
        }
    }
}
