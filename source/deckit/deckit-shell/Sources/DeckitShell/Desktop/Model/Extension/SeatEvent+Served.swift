//
//  SeatEvent+Served.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import DeckitSystem

extension SeatEvent {
    // MARK: - Initializer
    // The events of a kind of device the shell serves.
    init(_ device: Served.Device) {
        self.init(types: device.types, fields: device.fields)
    }

    // MARK: - Public
    // MARK: - Private
}
