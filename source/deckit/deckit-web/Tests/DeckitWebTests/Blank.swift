//
//  Blank.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import WebKit
@testable import DeckitWeb

@MainActor
final class Blank: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        try? SchemeAnswer(type: "text/html; charset=utf-8").answer(task)
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}
