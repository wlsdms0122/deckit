//
//  StepperFieldDelegate.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import AppKit

// What the stepper's field tells its stepper: each edit, Up and Down taken from the field editor before it moves the
// insertion point, and Return.
final class StepperFieldDelegate: NSObject, NSTextFieldDelegate {
    // MARK: - Property
    var field: StepperField

    // MARK: - Initializer
    init(_ field: StepperField) {
        self.field = field
    }

    // MARK: - Public
    func controlTextDidChange(_ notification: Notification) {
        guard let control = notification.object as? NSTextField else { return }
        field.text = control.stringValue
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveUp(_:)):
            field.stepped(1)
        case #selector(NSResponder.moveDown(_:)):
            field.stepped(-1)
        case #selector(NSResponder.insertNewline(_:)):
            field.submitted()
        default:
            return false
        }
        return true
    }
}
