//
//  MachineOpening.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// Opening outside the app: an address of the web in the browser, a file in its app, either brought forward when
// `activates`, and an address of another scheme in the app that opens its scheme.
@MainActor
public protocol MachineOpening: AnyObject {
    func open(web address: String, activates: Bool) async throws
    func open(file path: String, activates: Bool) async throws
    // The name of the app that opens addresses of the scheme of `address`, as a person reads it, or "" for none.
    func app(for address: String) -> String
    func open(app address: String) async throws
}
