//
//  NativeModule.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A web mod's native module: one instance per process, made with what it is handed once the app starts it. Its methods
// are read once, as it starts; a name with dots is the path of a nested method, as a JS module's are walked, and
// `on` is no method: it is how the page hears what the module emits. `dispose` is the module's orderly end, which the
// app asks for before it ends the process.
@MainActor
open class NativeModule {
    public typealias Method = @MainActor ([Value]) async throws -> Value

    // MARK: - Property
    public let context: ModuleContext

    open var methods: [String: Method] { [:] }

    // MARK: - Initializer
    public required init(_ context: ModuleContext) {
        self.context = context
    }

    // MARK: - Public
    open func dispose() async {}

    // MARK: - Private
}
