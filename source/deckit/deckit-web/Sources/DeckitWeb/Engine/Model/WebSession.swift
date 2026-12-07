//
//  WebSession.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A web session of a mod's, by its name.
struct WebSession: Hashable {
    let mod: String
    let name: String
}
