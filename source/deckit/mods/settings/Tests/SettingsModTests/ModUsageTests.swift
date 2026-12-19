//
//  ModUsageTests.swift
//  SettingsModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import SettingsMod

struct ModUsageTests {
    // MARK: - Public
    @Test("a row's usage says each place a mod has something in, as the web's, and the layers that keep it")
    func parts() {
        let usage = Value.object([
            "data": .object(["count": .number(3), "capped": .bool(true), "hidden": .bool(true)]),
            "records": .object(["count": .number(1)]),
            "values": .object(["count": .number(0)]),
            "kept": .array([.string("shell"), .string("web"), .string("spaces")])
        ])
        #expect(ModUsage(usage).text == "3+ data files and hidden ones · 1 record · window frames · "
            + "site data and downloads · spaces")
        let hidden = Value.object([
            "data": .object(["count": .number(0), "hidden": .bool(true)]),
            "records": .object(["count": .number(0)]),
            "values": .object(["count": .number(2), "hidden": .bool(true)])
        ])
        #expect(ModUsage(hidden).parts == ["hidden data files", "2 values"])
    }

    @Test("a row whose mod has nothing anywhere says nothing is stored")
    func nothing() {
        let usage = Value.object([
            "data": .object(["count": .number(0)]),
            "records": .object(["count": .number(0)]),
            "values": .object(["count": .number(0)])
        ])
        #expect(ModUsage(usage).text == ModUsage.nothing)
        #expect(ModUsage(nil).text == "Nothing stored")
    }
}
