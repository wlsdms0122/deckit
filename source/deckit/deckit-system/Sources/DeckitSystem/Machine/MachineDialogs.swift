//
//  MachineDialogs.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck

// What hands deckit what any page asks and waits on, its dialog.
@MainActor
public protocol MachineDialogs: AnyObject {
    // `answer(page, dialog)` hears every page's dialog from now on, given once; until then every page is refused. What
    // it answers is the page's reply, and nil, or a reply not of the dialog's kind, is the refusal: done, false, null,
    // and leaves.
    func dialogs(_ answer: @escaping @MainActor (any Page, PageDialog) async -> JSONValue?)
    // `ended()` hears that the page closed, its document was replaced or its process ended. Answers what stops it.
    func watch(_ page: any Page, ended: @escaping @MainActor () -> Void) -> @MainActor () -> Void
}
