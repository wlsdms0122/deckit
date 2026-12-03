//
//  WebReaching.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// Where a request fetched through a web session may go: `reach(url)` throws why it may not go to `url`.
@MainActor
public protocol WebReaching: AnyObject {
    func reach(_ url: URL) throws
}
