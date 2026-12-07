//
//  RefusalTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
@testable import Deck
import Deckit
import DeckitSystem

// What a refusal is told apart by where it crosses: its kind and the stage it is refused at.
@Suite("Refusal")
struct RefusalTests {
    // MARK: - Property
    private static let refusals: [(any Refusal, String?)] = [
        (ErasureError.notAPrincipal("x"), "INVALID_ARGUMENT"),
        (AuthenticationError.notAuthenticated, "NOT_AUTHENTICATED"),
        (AuthenticationError.notANonce, "INVALID_ARGUMENT"),
        (AuthenticationError.notAPrincipal("X"), "INVALID_ARGUMENT"),
        (AuthenticationError.notAKey(.ed25519), "INVALID_ARGUMENT"),
        (AuthenticationError.unreadable("a"), "UNREADABLE"),
        (EventError.reserved("x/api:owner-changed"), "NOT_PERMITTED"),
        (ConnectionError.notRunning("a"), "NOT_RUNNING"),
        (ConnectionError.ended, "ENDED"),
        (ConnectionError.notAnEnd(principal: "a"), "NOT_AN_END"),
        (ConnectionError.lifecycleEnded(Endpoint(principal: "a", run: 1, lifecycle: 0)), "ENDED"),
        (ConnectionError.ownId("a"), "INVALID_ARGUMENT"),
        (ConnectionError.outOfReach(principal: "b", client: "a"), "NOT_PERMITTED"),
        (ConnectionError.notExported(name: "b", principal: "b"), "NOT_EXPORTED"),
        (ConnectionError.unsupportedVersion(name: "b/api", principal: "b", major: 2), "UNSUPPORTED_VERSION"),
        (InstallError.nested, "NESTED"),
        (InstallError.notInstalled("a"), "NOT_INSTALLED"),
        (InstallError.readInPlace(id: "a", folder: "/a"), "READ_IN_PLACE"),
        (LaunchError.notPermitted(mod: "a", permission: "deckit.mods"), "NOT_PERMITTED"),
        (LaunchError.notInstalled("a"), "NOT_INSTALLED"),
        (LaunchError.relaunchLimit("a"), "RELAUNCH_LIMIT"),
        (LaunchError.timedOut(mod: "a", problem: "late"), "TIMED_OUT"),
        (LaunchError.notLaunched(mod: "a", problem: "threw"), "NOT_LAUNCHED"),
        (LaunchError.alreadyRunning("a"), "ALREADY_RUNNING"),
        (DeckSettingsError.unreadable("deck.json"), "UNREADABLE"),
        (PinError.notProvider(interface: "x/api", principal: "a"), "NOT_PROVIDER"),
        (LifecycleError.transition(principal: "a", number: 1, transition: .crash, state: .notRunning), "TRANSITION"),
        (ModFolderError.notLoadable("p"), "NOT_LOADABLE"),
        (ManifestError.permissionDefined("p"), "PERMISSION"),
        (ManifestError.fieldDefined("f"), "FIELD"),
        (PrincipalStorageError.notAPrincipal("x"), "INVALID_ARGUMENT"),
        (RecordError.notAKey("k"), "INVALID_ARGUMENT"),
        (RecordError.outOfSpace("k"), "QUOTA_EXCEEDED"),
        (PrincipalStateError.notAName("N"), "NAME"),
        (PrincipalStateError.reserved("n"), "RESERVED"),
        (UserError.notAPrincipal("X"), "INVALID_ARGUMENT"),
        (UserError.isMod("a"), "REFUSED"),
        (UserError.notAUser("a"), "NOT_FOUND"),
        (SeatError.refused, "REFUSED"),
        (SeatError.notAsking("t1"), "NOT_FOUND"),
        (SeatError.localOpen, "REFUSED"),
        (SeatError.notATime(-1), "INVALID_ARGUMENT"),
        (StateError.notAKey("k"), "INVALID_ARGUMENT"),
        (StateError.notAFolder("f"), "FOLDER"),
        (StateError.reserved("keys"), "RESERVED"),
        (CoreError.notInitialized, nil),
    ]

    private static let stages: [(any Refusal, String)] = [
        (ModFolderError.notLoadable("p"), "read"),
        (LaunchError.relaunchLimit("a"), "launch"),
        (LaunchError.timedOut(mod: "a", problem: "late"), "launch"),
        (LaunchError.notLaunched(mod: "a", problem: "threw"), "launch"),
        (LaunchError.notPermitted(mod: "a", permission: "deckit.mods"), "call"),
        (LaunchError.notInstalled("a"), "call"),
        (LaunchError.alreadyRunning("a"), "call"),
        (AuthenticationError.notAuthenticated, "call"),
        (SeatError.refused, "call"),
        (InstallError.nested, "call"),
        (InstallError.readInPlace(id: "a", folder: "/a"), "call"),
        (RecordError.notAKey("k"), "call"),
    ]

    // MARK: - Initializer
    // MARK: - Test
    @Test("a refusal has the kind it is told apart by", arguments: refusals)
    func refusalHasItsKind(refusal: any Refusal, kind: String?) {
        // Given
        // When
        let sut = refusal.kind

        // Then
        #expect(sut == kind)
    }

    @Test("a refusal has the stage it is refused at", arguments: stages)
    func refusalHasItsStage(refusal: any Refusal, stage: String) {
        // Given
        // When
        let sut = refusal.stage

        // Then
        #expect(sut == stage)
    }

    // MARK: - Private
}
