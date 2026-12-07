//
//  AppFieldsTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
import Deck
@testable import DeckitShell

// The manifest fields the apps read of a mod (deckit-sdk/shell/mods/field.js): whether it is an app, its icon's path
// and icon, and its keywords.
@Suite("AppFields")
struct AppFieldsTests {
    @Test("a mod is an app unless its activationPolicy is accessory")
    func isApp() {
        #expect(AppFields.isApp([:]))
        #expect(AppFields.isApp(["activationPolicy": .string("regular")]))
        #expect(AppFields.isApp(["activationPolicy": .number(1)]))
        #expect(!AppFields.isApp(["activationPolicy": .string("accessory")]))
    }

    @Test("the icon's path is a string that is not empty, else none")
    func iconPath() {
        #expect(AppFields.iconPath(["icon": .string("icon.svg")]) == "icon.svg")
        #expect(AppFields.iconPath(["icon": .string("")]) == nil)
        #expect(AppFields.iconPath(["icon": .number(1)]) == nil)
        #expect(AppFields.iconPath([:]) == nil)
    }

    @Test("an icon is an SVG image with a square viewBox at most iconBytes, else empty")
    func icon() {
        let square = #"<svg viewBox="0 0 24 24"/>"#
        let declared = #"<?xml version="1.0"?><!-- an icon --><!DOCTYPE svg><svg id='i' viewBox='0,0,8,8'></svg>"#
        #expect(AppFields.icon(square) == square)
        #expect(AppFields.icon(declared) == declared)
        #expect(AppFields.icon(#"<SVG viewBox="0 0 1 1">"#) == #"<SVG viewBox="0 0 1 1">"#)
        #expect(AppFields.icon(nil) == "")
        #expect(AppFields.icon(#"<svg viewBox="0 0 24 12"/>"#) == "", "a viewBox that is not square")
        #expect(AppFields.icon(#"<svg viewBox="0 0 0 0"/>"#) == "", "a viewBox with no size")
        #expect(AppFields.icon(#"<svg viewBox="0 0 a a"/>"#) == "", "a viewBox that is no numbers")
        #expect(AppFields.icon(#"<svg viewBox="0 0 1"/>"#) == "", "a viewBox of three numbers")
        #expect(AppFields.icon(#"<svg width="1"/>"#) == "", "no viewBox")
        #expect(AppFields.icon(#"<svgx viewBox="0 0 1 1"/>"#) == "", "a root that is no svg")
        #expect(AppFields.icon(#"<g/><svg viewBox="0 0 1 1"/>"#) == "", "an element ahead of the root")
        #expect(AppFields.icon("not an image") == "")
        let padded = #"<svg viewBox="0 0 1 1">"# + String(repeating: " ", count: AppFields.iconBytes)
        #expect(AppFields.icon(padded) == "", "more than iconBytes")
    }

    @Test("the keywords are the strings of keywords that are not empty, in order")
    func keywords() {
        #expect(AppFields.keywords(["keywords": .array([.string("first"), .number(7), .string(""), .string("b")])])
            == ["first", "b"])
        #expect(AppFields.keywords(["keywords": .string("first")]).isEmpty)
        #expect(AppFields.keywords([:]).isEmpty)
    }
}
