//
//  View+Drag.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Deck
import SwiftUI

extension View {
    // MARK: - Public
    // The area that holds one drag at a time, as `ui.dragSource` and `ui.dropTarget` share the page's area: its drag
    // sources and drop targets lie in it, and the label is drawn over it. Escape takes the label back.
    public func dragArea() -> some View {
        modifier(DragAreaModifier())
    }

    // The view lifted by a press, a seat's too, that travels past the slop: the label of `carried` under the pointer,
    // the view faded, until the press lets go. A press with no such travel stays a press. Nil carries nothing.
    public func dragSource(_ carried: DragCarried?) -> some View {
        modifier(DragSourceModifier(carried: carried))
    }

    // Where a thing of `kind` can land in the view: `placeAt(point, payload)` answers the place under the pointer,
    // the point in the view, or nil; `onDrop(payload, place)` takes it on a place that does not stay.
    public func dropTarget(
        kind: String,
        placeAt: @escaping (CGPoint, JSONValue) -> DropPlace?,
        onDrop: @escaping (JSONValue, DropPlace) -> Void
    ) -> some View {
        modifier(DropTargetModifier(kind: kind, placeAt: placeAt, onDrop: onDrop))
    }

    // The view lit while the place under the pointer has `mark`: ringed where the thing would land, outlined faintly
    // where it already is.
    public func dropMark(_ mark: String) -> some View {
        modifier(DropMarkModifier(mark: mark))
    }
}
