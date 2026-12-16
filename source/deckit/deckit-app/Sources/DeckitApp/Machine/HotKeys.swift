//
//  HotKeys.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import Carbon.HIToolbox
import DeckitShell

// Keystrokes held as the machine's hot keys, each heard wherever it is pressed.
@MainActor
final class HotKeys: MachineKeys {
    // MARK: - Property
    nonisolated private static let signature: OSType = 0x444B_4954

    private var handler: EventHandlerRef?
    private var held: [UInt32: EventHotKeyRef] = [:]
    private var pressing: [UInt32: @MainActor () -> Void] = [:]
    private var next: UInt32 = 1

    // MARK: - Initializer
    isolated deinit {
        if let handler { RemoveEventHandler(handler) }
    }

    // MARK: - Public
    func hold(_ keystroke: Chord.Keystroke, pressed: @escaping @MainActor () -> Void) -> (@MainActor () -> Void)? {
        guard let hotKey = HotKey(keystroke), install() else { return nil }
        let id = next
        next += 1
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            hotKey.code,
            hotKey.modifiers,
            EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(),
            OptionBits(kEventHotKeyExclusive),
            &reference
        )
        guard status == noErr, let reference else { return nil }
        held[id] = reference
        pressing[id] = pressed

        return { [weak self] in self?.release(id) }
    }

    // MARK: - Private
    // Whether the handler hearing the hot keys' presses is installed.
    private func install() -> Bool {
        guard handler == nil else { return true }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, data in
                var id = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &id
                )
                guard status == noErr, id.signature == HotKeys.signature else { return OSStatus(eventNotHandledErr) }
                let number = id.id
                let address = UInt(bitPattern: data)
                Task { @MainActor in
                    guard let pointer = UnsafeRawPointer(bitPattern: address) else { return }
                    Unmanaged<HotKeys>.fromOpaque(pointer).takeUnretainedValue().pressed(number)
                }

                return noErr
            },
            1,
            &spec,
            Unmanaged.passUnretained(self).toOpaque(),
            &handler
        )

        return status == noErr
    }

    private func pressed(_ id: UInt32) {
        pressing[id]?()
    }

    private func release(_ id: UInt32) {
        guard let reference = held.removeValue(forKey: id) else { return }
        UnregisterEventHotKey(reference)
        pressing[id] = nil
    }
}
