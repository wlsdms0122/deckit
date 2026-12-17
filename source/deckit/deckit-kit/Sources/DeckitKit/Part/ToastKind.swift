//
//  ToastKind.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// What a toast tells, as `ui.toast`'s `kind` names it: what was `done`, read as a status, or a `failure`, read out as
// an alert, which stays until it is closed.
public enum ToastKind: Sendable {
    case done
    case failure
}
