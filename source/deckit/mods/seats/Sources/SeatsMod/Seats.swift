//
//  Seats.swift
//  SeatsMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import DeckitKit

// Who sits at the desktop, in the status bar: an item that is there while a seat sits beside the first, and under it
// a view of the seats (`SeatsScreen`). It runs from the start; what it knows of the seats is the shell's to tell
// (`shell.seats`), so its item stands only while a screen does.
final class Seats: NativeMod {
    // MARK: - Property
    private static let interface = "status-bar/items"
    // The status bar's exports, while it is connected.
    private var bar: Value?
    // The item as it is to stand, or nil for none, and whether the bar holds one of this mod's.
    private var item: SeatItem?
    private var isGiven = false
    // What is on screen, while it is attached, and the bar's last call, which the next waits on.
    private var screen: SeatsScreen?
    private var told: Task<Void, Never>?

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        deckit.exports.register(connect: { [unowned self] _ in
            .object([
                "runCommand": .function(Function { [unowned self] args in
                    try await run(args.first?.string ?? "")
                    return .null
                })
            ])
        })
        _ = deckit.dependencies.onConnect(Self.interface) { [weak self] connected in
            self?.bar = connected
            self?.isGiven = false
            self?.tell()
            return { [weak self] in self?.bar = nil }
        }
    }

    override func attach(_ shell: ShellHandle, _ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        let screen = SeatsScreen(shell: shell) { [weak self] item in
            self?.item = item
            self?.tell()
        }
        self.screen = screen
        try await screen.start()
    }

    override func detach() async {
        screen?.end()
        screen = nil
        item = nil
        tell()
    }

    // MARK: - Private
    private func run(_ command: String) async throws {
        guard command == SeatsModel.command else {
            throw SeatsError(message: "Seats has no command \(command)")
        }
        guard let screen else { throw SeatsError(message: "no screen shows the seats now") }
        try await screen.toggle()
    }

    // The bar holds the item as it is to stand, or none.
    private func tell() {
        guard let bar, item != nil || isGiven else { return }
        let call = item.map { ("set", [$0.value]) } ?? ("remove", [])
        isGiven = item != nil
        let before = told
        told = Task {
            await before?.value
            do {
                guard case let .function(member)? = bar.member(call.0) else {
                    throw SeatsError(message: "the status bar has no \(call.0)")
                }
                _ = try await member.call(call.1)
            } catch {
                FileHandle.standardError.write(Data("[seats] the item is not shown: \(error)\n".utf8))
            }
        }
    }
}
