//
//  Loaded.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import WebKit
@testable import DeckitWeb

@MainActor
final class Loaded: NSObject, WKNavigationDelegate {
    private(set) var done = false

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        done = true
    }
}
