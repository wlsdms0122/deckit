//
//  StepperField.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI

// The stepper's number field, a plain text field as the web stepper's: Up and Down in it tell `stepped` +1 and -1,
// Return tells `submitted`, and what is typed is kept in `text`.
struct StepperField: NSViewRepresentable {
    // MARK: - Property
    @Binding var text: String
    let label: String
    let color: NSColor
    let stepped: (Double) -> Void
    let submitted: () -> Void

    // MARK: - Public
    func makeCoordinator() -> StepperFieldDelegate {
        StepperFieldDelegate(self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(string: text)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.alignment = .center
        field.placeholderString = label
        field.font = .systemFont(ofSize: DeckitToken.body.size)
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.field = self
        field.textColor = color
        if field.stringValue != text { field.stringValue = text }
    }
}
