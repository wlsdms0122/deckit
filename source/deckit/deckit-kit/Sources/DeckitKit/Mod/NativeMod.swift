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
    open func stop() async {}
    open func detach() async {}
    open func open() {}

    // MARK: - Private
}

// What the layers hand a native mod's start beside its handle.
@MainActor
public struct Frameworks {
    // MARK: - Property
    // MARK: - Initializer
    init() {}

    // MARK: - Public
    // MARK: - Private
}
