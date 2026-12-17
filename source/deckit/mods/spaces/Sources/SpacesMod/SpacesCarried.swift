//
//  SpacesCarried.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import Deck

// What a window dragged off a miniature carries: the window and the space it is in.
struct SpacesCarried {
    // MARK: - Property
    let window: Int
    let space: String

    // MARK: - Initializer
    init?(_ payload: JSONValue) {
        guard case let .array(values) = payload, values.count == 2,
              case let .number(window) = values[0], case let .string(space) = values[1] else { return nil }
        self.window = Int(window)
        self.space = space
    }
}
