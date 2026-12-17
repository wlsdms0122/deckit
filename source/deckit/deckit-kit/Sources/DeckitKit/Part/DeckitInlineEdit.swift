//
//  DeckitInlineEdit.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import AppKit
import SwiftUI

// The kit's inline edit, as `ui.inlineEdit` makes one: `text` as its words until `isEditing` is set on its action,
// then a field of it in its place, holding the focus with all of it chosen, or what comes before its last dot with
// `selectStem`. Return asks `commit(text)`, which answers nothing or why it refused, and closes the field unless it
// refused; leaving the field asks it and closes it; Escape or an emptied field gives up, the words as they were. The
// words read as text, the field as a `textbox` named `name` with its value, as the page's field reads.
public struct DeckitInlineEdit: View {
    // MARK: - Property
    @Binding private var isEditing: Bool
    @State private var draft = ""
    @FocusState private var isFocused: Bool
    private let text: String
    private let name: String
    private let selectStem: Bool
    private let commit: (String) -> String?

    public var body: some View {
        if isEditing {
            TextField(name, text: $draft)
                .textFieldStyle(.plain)
                .font(DeckitToken.body.font)
                .read(role: "textbox", name: name, states: isFocused ? ["focused"] : [], value: draft)
                .focused($isFocused)
                .onSubmit { end(closing: false) }
                .onExitCommand { isEditing = false }
                .onChange(of: isFocused) { _, focused in
                    if !focused { end(closing: true) }
                }
                .onAppear(perform: begin)
        } else {
            DeckitText(text)
        }
    }

    // MARK: - Initializer
    public init(
        _ text: String,
        isEditing: Binding<Bool>,
        name: String = "",
        selectStem: Bool = false,
        commit: @escaping (String) -> String?
    ) {
        self.text = text
        _isEditing = isEditing
        self.name = name
        self.selectStem = selectStem
        self.commit = commit
    }

    // MARK: - Private
    private func begin() {
        draft = text
        isFocused = true
        let dot = (text as NSString).range(of: ".", options: .backwards).location
        let length = selectStem && dot != NSNotFound && dot > 0 ? dot : (text as NSString).length
        DispatchQueue.main.async {
            let editors = NSApp.windows.compactMap { $0.firstResponder as? NSTextView }
            editors.first { $0.string == text }?.setSelectedRange(NSRange(location: 0, length: length))
        }
    }

    // What was typed asked of `commit` while the field is open, unless it was emptied or is as it was; the field closed
    // with `closing` or once it was not refused.
    private func end(closing: Bool) {
        guard isEditing else { return }
        let given = draft.trimmingCharacters(in: .whitespaces)
        guard !given.isEmpty, given != text else {
            isEditing = false
            return
        }
        let refusal = commit(given)
        if closing || refusal == nil { isEditing = false }
    }
}
