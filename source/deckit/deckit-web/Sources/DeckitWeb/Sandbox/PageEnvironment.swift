//
//  PageEnvironment.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// What a mod's page tells and asks on a carrier that is not deckit's own: what the app around the page hears.
@MainActor
public protocol PageEnvironment: AnyObject {
    func page(_ page: ModPage, told body: JSONValue, on carrier: String)
    func page(_ page: ModPage, asked body: JSONValue, on carrier: String) async throws -> JSONValue
}
