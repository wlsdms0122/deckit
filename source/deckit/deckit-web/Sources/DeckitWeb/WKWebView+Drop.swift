//
//  WKWebView+Drop.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import WebKit

extension WKWebView {
    // `files` dragged in from outside the app and dropped at `point`, from the view's top left, each by reference as
    // the system's file browser drags it: dragged over the view first, and dropped once the page has had `settle` to
    // answer the drag. The drag is on a pasteboard of its own.
    public func sendDrop(_ files: [URL], at point: CGPoint, settle: Duration = .milliseconds(300)) async throws {
        guard let window, !isHiddenOrHasHiddenAncestor else { throw OffScreen() }
        let pasteboard = NSPasteboard.withUniqueName()
        pasteboard.writeObjects(files.map { ($0 as NSURL).fileReferenceURL() as NSURL? ?? $0 as NSURL })
        let drag = Drag(window: window, location: convert(point, to: nil), pasteboard: pasteboard)
        _ = draggingEntered(drag)
        _ = draggingUpdated(drag)
        try await Task.sleep(for: settle)
        _ = draggingUpdated(drag)
        try await Task.sleep(for: settle)
        if prepareForDragOperation(drag) { _ = performDragOperation(drag) }
        concludeDragOperation(drag)
    }
}
