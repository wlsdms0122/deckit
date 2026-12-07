//
//  StoreInUse.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// A data store asked to be removed while a page of it is open.
public struct StoreInUse: Error, CustomStringConvertible {
    public let store: UUID
    public var description: String { "a page of the data store \(store) is open" }
}
