//
//  SurfaceLayers.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import QuartzCore

// The process's end of the `layer` carrier: each surface's layer is handed to a context of its own on the process's
// window server connection, and the app shows the context by its id. The classes and functions it needs are looked up
// at run time, never linked; where one is missing, there is no such carrier.
@MainActor
final class SurfaceLayers: SurfaceCarrier {
    // MARK: - Property
    static let carrier = "layer"

    private typealias Connection = @convention(c) () -> UInt32
    private typealias Make = @convention(c) (AnyClass, Selector, UInt32, NSDictionary) -> Unmanaged<NSObject>?

    private static let everywhere = UnsafeMutableRawPointer(bitPattern: -2)
    private static let making = NSSelectorFromString("contextWithCGSConnection:options:")
    private static let called = ["setLayer:", "contextId"].map(NSSelectorFromString)

    private let type: AnyClass
    private let make: Make
    private let connection: Connection
    private let options: NSDictionary
    private var contexts: [Int: NSObject] = [:]

    // MARK: - Initializer
    // Nil where `CAContext`, its making, `setLayer:`, `contextId` or `CGSMainConnectionID` is not found.
    init?() {
        guard let type = NSClassFromString("CAContext"), let meta = object_getClass(type),
            class_respondsToSelector(meta, Self.making),
            Self.called.allSatisfy({ class_respondsToSelector(type, $0) }),
            let implementation = class_getMethodImplementation(meta, Self.making),
            let connection = dlsym(Self.everywhere, "CGSMainConnectionID")
        else { return nil }
        self.type = type
        make = unsafeBitCast(implementation, to: Make.self)
        self.connection = unsafeBitCast(connection, to: Connection.self)
        if let key = dlsym(Self.everywhere, "kCAContextCIFilterBehavior") {
            let name = unsafeBitCast(key.load(as: UnsafeRawPointer.self), to: NSString.self)
            options = [name: "ignore"]
        } else {
            options = [:]
        }
    }

    // MARK: - Public
    // A new context of `layer` for the surface `id`, and its id; nil where it is not made.
    func show(_ id: Int, _ layer: CALayer) -> UInt32? {
        forget(id)
        guard let context = make(type, Self.making, connection(), options)?.takeUnretainedValue() else { return nil }
        context.setValue(layer, forKey: "layer")
        guard let number = context.value(forKey: "contextId") as? NSNumber else { return nil }
        contexts[id] = context
        return number.uint32Value
    }

    func size(_ id: Int, width: Double, height: Double, scale: Double) throws {}

    // The window server shows the layer as it is: nothing to copy.
    func render(_ id: Int, _ layer: CALayer) throws -> Bool {
        true
    }

    func forget(_ id: Int) {
        guard let context = contexts.removeValue(forKey: id) else { return }
        let invalidate = NSSelectorFromString("invalidate")
        if context.responds(to: invalidate) { context.perform(invalidate) }
    }
}
