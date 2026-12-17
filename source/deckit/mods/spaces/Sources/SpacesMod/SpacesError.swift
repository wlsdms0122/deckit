//
//  SpacesError.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation

struct SpacesError: Error, CustomStringConvertible {
    // MARK: - Property
    let message: String

    var description: String { message }
}
