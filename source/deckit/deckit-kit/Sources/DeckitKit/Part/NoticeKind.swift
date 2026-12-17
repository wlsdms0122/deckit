//
//  NoticeKind.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// What a notice tells, as `ui.notice`'s `kind` names it: a `failure`, read out as an alert, or a `warning`.
public enum NoticeKind: Sendable {
    case failure
    case warning
}
