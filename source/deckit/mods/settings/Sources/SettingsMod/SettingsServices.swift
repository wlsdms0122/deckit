//
//  SettingsServices.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The exports of each service while it is connected, as `deckit.dependencies.onConnect` hands them; one gone is nil.
@MainActor
final class SettingsServices {
    // MARK: - Property
    private var held: [SettingsService: Value] = [:]
    // Heard with the service each time one is connected or gone.
    var onChange: (SettingsService) -> Void = { _ in }

    // MARK: - Public
    func exports(of service: SettingsService) -> Value? {
        held[service]
    }

    func connect(_ service: SettingsService, _ exports: Value) {
        held[service] = exports
        onChange(service)
    }

    func disconnect(_ service: SettingsService) {
        held[service] = nil
        onChange(service)
    }
}
