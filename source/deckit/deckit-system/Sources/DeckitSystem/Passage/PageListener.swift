//
//  PageListener.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// What hears a page: each tell (`{ channel, payload }`, or a question's answer `{ channel, id, value|error }`), each
// ask, answered `{ value }` or `{ error }`, the page waiting on one asked `sync`, and each end of its document.
@MainActor
public protocol PageListener: AnyObject {
    func page(_ page: any Page, told message: JSONValue)
    func page(_ page: any Page, asked message: JSONValue, sync: Bool) async -> JSONValue
    func page(_ page: any Page, ended ending: PageEnding)
}
