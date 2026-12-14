//
//  WKWebView+Covered.swift
//  DeckitWeb
//
//  Created by JSilver on 12/9/26.
//

import WebKit

extension WKWebView {
    // MARK: - Public
    // WebKit's setting that keeps a page seen, its animation frames running, while other windows cover its window,
    // where it has it.
    func runWhileCovered() {
        let selector = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:")
        guard responds(to: selector) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(method(for: selector), to: Setter.self)(self, selector, false)
    }
}
