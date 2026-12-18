// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "Deckit",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "Deck", targets: ["Deck"]),
        .library(name: "Deckit", targets: ["Deckit"]),
        .library(name: "DeckitWire", targets: ["DeckitWire"]),
        .library(name: "DeckitSystem", targets: ["DeckitSystem"]),
        .library(name: "DeckitWeb", targets: ["DeckitWeb"]),
        .library(name: "DeckitNative", targets: ["DeckitNative"]),
        .library(name: "DeckitKit", targets: ["DeckitKit"]),
        .library(name: "DeckitShell", targets: ["DeckitShell"]),
        .executable(name: "deckit", targets: ["DeckitServer"]),
        .executable(name: "DeckitApp", targets: ["DeckitApp"]),
        .executable(name: "packages-Package", targets: ["PackagesPackage"]),
        .executable(name: "editor-FileSystem", targets: ["EditorFileSystem"]),
        .executable(name: "finder-Disk", targets: ["FinderDisk"]),
        .executable(name: "note-NotesFolder", targets: ["NoteNotesFolder"]),
        .executable(name: "bot-Bot", targets: ["BotBot"]),
        .executable(name: "forge-Forge", targets: ["ForgeForge"]),
        .executable(name: "seats-Mod", targets: ["SeatsMod"]),
        .executable(name: "mods-Mod", targets: ["ModsMod"]),
        .executable(name: "spaces-Mod", targets: ["SpacesMod"]),
        .executable(name: "notifications-Mod", targets: ["NotificationsMod"]),
        .executable(name: "status-bar-Mod", targets: ["StatusBarMod"]),
        .executable(name: "switcher-Mod", targets: ["SwitcherMod"]),
        .executable(name: "settings-Mod", targets: ["SettingsMod"]),
        .executable(name: "playground-Mod", targets: ["PlaygroundMod"])
    ],
    targets: [
        .target(
            name: "Deck",
            path: "deckit/Sources/Deck"
        ),
        .target(
            name: "Deckit",
            dependencies: [
                "Deck"
            ],
            path: "deckit/Sources/Deckit"
        ),
        .target(
            name: "DeckitWire",
            dependencies: [
                "Deck"
            ],
            path: "deckit-wire/Sources/DeckitWire"
        ),
        // The Mach calls of the surface carriers, in C: the app's end in DeckitNative, the process's in DeckitKit.
        .target(
            name: "DeckitMach",
            path: "deckit-wire/Sources/DeckitMach",
            sources: [
                "DeckitMach.c"
            ],
            linkerSettings: [
                .linkedLibrary("bsm")
            ]
        ),
        .target(
            name: "DeckitSystem",
            dependencies: [
                "Deck",
                "Deckit",
                "DeckitWire"
            ],
            path: "deckit-system/Sources/DeckitSystem"
        ),
        // The folder of deckit-web's own package, a module Node loads: what of it runs without Node.
        .target(
            name: "DeckitWeb",
            dependencies: [
                "Deck",
                "DeckitSystem",
                "DeckitNative"
            ],
            path: "deckit-web/Sources/DeckitWeb",
            sources: [
                "Connect",
                "Engine",
                "Messages",
                "Sandbox",
                "SchemeAnswer.swift",
                "CookieKeeper.swift",
                "WebPageView.swift",
                "TrackingGate.swift",
                "WKWebView+Drop.swift",
                "WebPageView+Put.swift",
                "Model/Put.swift",
                "Model/PageMove.swift",
                "Model/Extension",
                "Model/KeyCode.swift",
                "HeldButtons.swift",
                "Drag.swift",
                "OffScreen.swift",
                "WKPreferences+OffScreen.swift",
                "WKWebView+Covered.swift",
                "WKWebView+Background.swift",
                "PutError.swift",
                "Menuless.swift",
                "PointerRelay.swift"
            ]
        ),
        .target(
            name: "DeckitNative",
            dependencies: [
                "Deck",
                "Deckit",
                "DeckitWire",
                "DeckitSystem",
                "DeckitMach"
            ],
            path: "deckit-native/Sources/DeckitNative"
        ),
        // The shell's Swift side, beside the scripts of deckit-shell's package.
        .target(
            name: "DeckitShell",
            dependencies: [
                "Deck",
                "DeckitWire",
                "DeckitSystem",
                "DeckitWeb",
                "DeckitNative"
            ],
            path: "deckit-shell/Sources/DeckitShell"
        ),
        .target(
            name: "DeckitKit",
            dependencies: [
                "Deck",
                "DeckitWire",
                "DeckitMach"
            ],
            path: "deckit-kit/Sources/DeckitKit"
        ),
        // A module the tests of both sides of the wire start.
        .executableTarget(
            name: "DeckitKitFixture",
            dependencies: [
                "DeckitKit"
            ],
            path: "deckit-kit/Tests/DeckitKitFixture"
        ),
        // A native mod the tests of a native run launch.
        .executableTarget(
            name: "DeckitKitModFixture",
            dependencies: [
                "DeckitKit"
            ],
            path: "deckit-kit/Tests/DeckitKitModFixture"
        ),
        // The window probe's module, which the test places in that mod's folder as native/Window.
        .executableTarget(
            name: "WindowProbeWindow",
            dependencies: [
                "DeckitKit"
            ],
            path: "deckit-kit/Tests/WindowProbeWindow"
        ),
        // The surface probe, a native mod the test ships with the app, its executable placed as native/Mod.
        .executableTarget(
            name: "SurfaceProbeMod",
            dependencies: [
                "DeckitKit"
            ],
            path: "deckit-kit/Tests/SurfaceProbeMod"
        ),
        // Packages' module, which deckit build places in that mod's folder as native/Package.
        .executableTarget(
            name: "PackagesPackage",
            dependencies: [
                "Deck",
                "Deckit",
                "DeckitKit"
            ],
            path: "mods/packages/native/Package"
        ),
        // The Editor's module, which deckit build places in that mod's folder as native/FileSystem.
        .executableTarget(
            name: "EditorFileSystem",
            dependencies: [
                "Deckit",
                "DeckitKit"
            ],
            path: "mods/editor/native/FileSystem"
        ),
        // The Finder's module, which deckit build places in that mod's folder as native/Disk.
        .executableTarget(
            name: "FinderDisk",
            dependencies: [
                "Deckit",
                "DeckitKit"
            ],
            path: "mods/finder/native/Disk"
        ),
        // The Note's module, which deckit build places in that mod's folder as native/NotesFolder.
        .executableTarget(
            name: "NoteNotesFolder",
            dependencies: [
                "Deckit",
                "DeckitKit"
            ],
            path: "mods/note/native/NotesFolder"
        ),
        // The Bot's module, which deckit build places in that mod's folder as native/Bot.
        .executableTarget(
            name: "BotBot",
            dependencies: [
                "Deck",
                "DeckitKit"
            ],
            path: "mods/bot/native/Bot"
        ),
        // The Forge's module, which deckit build places in that mod's folder as native/Forge.
        .executableTarget(
            name: "ForgeForge",
            dependencies: [
                "Deck",
                "DeckitKit"
            ],
            path: "mods/forge/native/Forge"
        ),
        // The Seats mod, which the native app ships in that mod's folder as native/Mod.
        .executableTarget(
            name: "SeatsMod",
            dependencies: [
                "DeckitKit"
            ],
            path: "mods/seats/Sources/SeatsMod"
        ),
        // The Mods mod, which the native app ships in that mod's folder as native/Mod.
        .executableTarget(
            name: "ModsMod",
            dependencies: [
                "DeckitKit"
            ],
            path: "mods/mods/Sources/ModsMod"
        ),
        // The Settings mod, which the native app ships in that mod's folder as native/Mod.
        .executableTarget(
            name: "SettingsMod",
            dependencies: [
                "DeckitKit"
            ],
            path: "mods/settings/Sources/SettingsMod"
        ),
        // The Spaces mod, which the native app ships in that mod's folder as native/Mod.
        .executableTarget(
            name: "SpacesMod",
            dependencies: [
                "Deck",
                "DeckitKit"
            ],
            path: "mods/spaces/Sources/SpacesMod"
        ),
        // The Notifications mod, which the native app ships in that mod's folder as native/Mod.
        .executableTarget(
            name: "NotificationsMod",
            dependencies: [
                "Deck",
                "DeckitKit"
            ],
            path: "mods/notifications/Sources/NotificationsMod"
        ),
        // The Status Bar mod, which the native app ships in that mod's folder as native/Mod.
        .executableTarget(
            name: "StatusBarMod",
            dependencies: [
                "Deck",
                "DeckitKit"
            ],
            path: "mods/status-bar/Sources/StatusBarMod"
        ),
        // The Switcher mod, which the native app ships in that mod's folder as native/Mod.
        .executableTarget(
            name: "SwitcherMod",
            dependencies: [
                "Deck",
                "DeckitKit"
            ],
            path: "mods/switcher/Sources/SwitcherMod"
        ),
        // The UI Playground mod, which the native app ships in that mod's folder as native/Mod.
        .executableTarget(
            name: "PlaygroundMod",
            dependencies: [
                "Deck",
                "DeckitKit"
            ],
            path: "mods/playground/Sources/PlaygroundMod"
        ),
        .executableTarget(
            name: "DeckitApp",
            dependencies: [
                "Deck",
                "Deckit",
                "DeckitWire",
                "DeckitSystem",
                "DeckitWeb",
                "DeckitNative",
                "DeckitKit",
                "DeckitShell"
            ],
            path: "deckit-app/Sources/DeckitApp"
        ),
        .executableTarget(
            name: "DeckitServer",
            dependencies: [
                "Deck",
                "Deckit",
                "DeckitSystem"
            ],
            path: "deckit/Sources/DeckitServer"
        ),
        .testTarget(
            name: "DeckTests",
            dependencies: [
                "Deck"
            ],
            path: "deckit/Tests/DeckTests"
        ),
        .testTarget(
            name: "DeckitTests",
            dependencies: [
                "Deck",
                "Deckit"
            ],
            path: "deckit/Tests/DeckitTests"
        ),
        .testTarget(
            name: "SeatsModTests",
            dependencies: [
                "DeckitKit",
                "SeatsMod"
            ],
            path: "mods/seats/Tests/SeatsModTests"
        ),
        .testTarget(
            name: "ModsModTests",
            dependencies: [
                "DeckitKit",
                "ModsMod"
            ],
            path: "mods/mods/Tests/ModsModTests"
        ),
        .testTarget(
            name: "SettingsModTests",
            dependencies: [
                "DeckitKit",
                "SettingsMod"
            ],
            path: "mods/settings/Tests/SettingsModTests"
        ),
        .testTarget(
            name: "SpacesModTests",
            dependencies: [
                "DeckitKit",
                "SpacesMod"
            ],
            path: "mods/spaces/Tests/SpacesModTests"
        ),
        .testTarget(
            name: "NotificationsModTests",
            dependencies: [
                "DeckitKit",
                "NotificationsMod"
            ],
            path: "mods/notifications/Tests/NotificationsModTests"
        ),
        .testTarget(
            name: "StatusBarModTests",
            dependencies: [
                "DeckitKit",
                "StatusBarMod"
            ],
            path: "mods/status-bar/Tests/StatusBarModTests"
        ),
        .testTarget(
            name: "SwitcherModTests",
            dependencies: [
                "DeckitKit",
                "SwitcherMod"
            ],
            path: "mods/switcher/Tests/SwitcherModTests"
        ),
        .testTarget(
            name: "PlaygroundModTests",
            dependencies: [
                "DeckitKit",
                "PlaygroundMod"
            ],
            path: "mods/playground/Tests/PlaygroundModTests"
        ),
        .testTarget(
            name: "DeckitWireTests",
            dependencies: [
                "Deck",
                "DeckitWire"
            ],
            path: "deckit-wire/Tests/DeckitWireTests"
        ),
        .testTarget(
            name: "DeckitSystemTests",
            dependencies: [
                "Deck",
                "Deckit",
                "DeckitWire",
                "DeckitSystem"
            ],
            path: "deckit-system/Tests/DeckitSystemTests"
        ),
        .testTarget(
            name: "DeckitWebTests",
            dependencies: [
                "Deck",
                "Deckit",
                "DeckitWire",
                "DeckitSystem",
                "DeckitWeb"
            ],
            path: "deckit-web/Tests/DeckitWebTests"
        ),
        .testTarget(
            name: "DeckitNativeTests",
            dependencies: [
                "Deck",
                "Deckit",
                "DeckitWire",
                "DeckitSystem",
                "DeckitWeb",
                "DeckitNative",
                "DeckitShell",
                "DeckitKitFixture",
                "DeckitKitModFixture"
            ],
            path: "deckit-native/Tests/DeckitNativeTests",
            resources: [
                .copy("Fixture/fixture.sh"),
                .copy("Fixture/mod.sh")
            ]
        ),
        .testTarget(
            name: "DeckitAppTests",
            dependencies: [
                "DeckitShell",
                "DeckitApp"
            ],
            path: "deckit-app/Tests/DeckitAppTests"
        ),
        .testTarget(
            name: "DeckitShellTests",
            dependencies: [
                "Deck",
                "DeckitWeb",
                "DeckitShell"
            ],
            path: "deckit-shell/Tests/DeckitShellTests"
        ),
        .testTarget(
            name: "DeckitKitTests",
            dependencies: [
                "Deck",
                "DeckitWire",
                "DeckitKit",
                "DeckitNative",
                "DeckitKitFixture"
            ],
            path: "deckit-kit/Tests/DeckitKitTests",
            resources: [
                .copy("Exchange")
            ]
        ),
        .testTarget(
            name: "DeckitServerTests",
            dependencies: [
                "DeckitServer"
            ],
            path: "deckit/Tests/DeckitServerTests",
            resources: [
                .copy("Golden")
            ]
        )
    ],
    swiftLanguageModes: [.v6]
)
