//
//  SwitcherStatus.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

// How the run of a picked action stands on its row: under way, ended, or thrown.
enum SwitcherStatus: String, Equatable {
    case running = "Running"
    case done = "Done"
    case failed = "Failed"
}
