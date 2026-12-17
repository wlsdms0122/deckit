//
//  NativeMod.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A native mod's class: the members, order and meaning of a mod's class, each left as the base's doing nothing. One
// instance per run, one run per process.
@MainActor
open class NativeMod {
    // MARK: - Property
    // MARK: - Initializer
    public required init() {}

    // MARK: - Public
    open func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {}
    // Where the app stacks the shell over deckit, after start: what it shows. Its windows close before detach.
    open func attach(_ shell: ShellHandle, _ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {}
    open func stop() async {}
    open func detach() async {}
    open func open() {}

    // MARK: - Private
}
