//
//  FilesDropTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import Testing
@testable import DeckitKit

// A drop on a window's file drop target hands on the paths the shell answers, else the file URLs it carries.
@Suite("Files drop")
@MainActor
struct FilesDropTests {
    // MARK: - Public
    @Test("the paths the shell answers for the drop are handed on")
    func shellPaths() async {
        let drop = FilesDrop(paths: { ["/Mods/clock", "/Mods/notes"] }, dropped: { _ in })

        #expect(await drop.resolve([Self.provider("/Elsewhere/a")]) == ["/Mods/clock", "/Mods/notes"])
    }

    @Test("where the shell answers none, or its handle ended, the file URLs the drop carries are")
    func carriedPaths() async {
        let none = FilesDrop(paths: { [] }, dropped: { _ in })
        let ended = FilesDrop(paths: { try await ShellFiles(nil).dropped(surface: "main") }, dropped: { _ in })

        #expect(await none.resolve([Self.provider("/Mods/clock")]) == ["/Mods/clock"])
        #expect(await ended.resolve([Self.provider("/Mods/a"), Self.provider("/Mods/b")]) == ["/Mods/a", "/Mods/b"])
    }

    @Test("a drop of nothing is not taken; a drop of files is, its paths handed on once")
    func takes() async throws {
        var handed: [[String]] = []
        let drop = FilesDrop(paths: { ["/Mods/clock"] }, dropped: { handed.append($0) })

        #expect(!drop.take([]))
        #expect(drop.take([Self.provider("/Mods/clock")]))
        try await Task.sleep(for: .milliseconds(200))

        #expect(handed == [["/Mods/clock"]])
    }

    // MARK: - Private
    private static func provider(_ path: String) -> NSItemProvider {
        NSItemProvider(object: URL(fileURLWithPath: path) as NSURL)
    }
}
