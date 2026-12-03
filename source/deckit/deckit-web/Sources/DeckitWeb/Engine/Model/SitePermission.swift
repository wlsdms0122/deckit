//
//  SitePermission.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// What a site may have, by the names the web platform gives each (deckit-shell/web/engine/model/site-permission.js):
// asked of the mod showing it, let through without asking, or, for what a browser only checks, said yes to when checked
// and refused when asked for. Anything else is refused.
enum SitePermission {
    enum Rule {
        case ask
        case allow
        case checked
        case refuse
    }

    // MARK: - Property
    static let asked = ["notifications", "clipboard-read", "geolocation", "microphone", "camera", "display-capture"]
    static let unasked = ["fullscreen", "clipboard-write", "pointer-lock", "keyboard-lock", "encrypted-media"]
    static let checked = ["local-network-access"]
    // What a site reaches that the system guards with a permission of its own, and that permission: a mod's site has
    // it only while the mod is granted that permission.
    static let guarded = [
        "clipboard-read": "system.clipboard-read",
        "clipboard-write": "system.clipboard-write"
    ]
    // The schemes the web uses itself, whose addresses no site opens in an app. The app for any other scheme is asked
    // per scheme, as `open:<scheme>`.
    static let neverOut: Set<String> = [
        "javascript", "data", "blob", "file", "filesystem", "about", "http", "https", "ws", "wss"
    ]
    // A scheme as an address writes it, in lower case.
    private static var scheme: Regex<Substring> { /^[a-z][a-z0-9+.-]*$/ }

    // MARK: - Public
    static func rule(of name: String) -> Rule {
        if asked.contains(name) { return .ask }
        if checked.contains(name) { return .checked }
        return unasked.contains(name) ? .allow : .refuse
    }

    // The permission of the system's a mod is granted for its sites to have `name`, or nil where none guards it.
    static func guardOf(_ name: String) -> String? {
        guarded[name]
    }

    // Whether a site may be asked for the app that opens addresses of `scheme`, in lower case.
    static func opensOut(_ scheme: String) -> Bool {
        scheme.wholeMatch(of: Self.scheme) != nil && !neverOut.contains(scheme)
    }

    // Whether `permission` is one a mod lets a site have, or takes back: one the site is asked for, or `open:<scheme>`.
    static func isAsked(_ permission: String) -> Bool {
        if rule(of: permission) == .ask { return true }
        return permission.hasPrefix("open:") && opensOut(String(permission.dropFirst("open:".count)))
    }
}
