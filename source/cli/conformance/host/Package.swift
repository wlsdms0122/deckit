// swift-tools-version: 6.3

import PackageDescription

// The conformance runner's host app (conformance/run.js starts it), deckit's libraries put together over a machine
// that keeps each thing it is asked for a look.
let package = Package(
    name: "ConformanceHost",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "deckit-conformance-host", targets: ["ConformanceHost"])
    ],
    dependencies: [
        .package(path: "../../../deckit")
    ],
    targets: [
        .executableTarget(
            name: "ConformanceHost",
            dependencies: [
                .product(name: "Deck", package: "deckit"),
                .product(name: "Deckit", package: "deckit"),
                .product(name: "DeckitWire", package: "deckit"),
                .product(name: "DeckitSystem", package: "deckit"),
                .product(name: "DeckitWeb", package: "deckit"),
                .product(name: "DeckitShell", package: "deckit")
            ],
            path: "Sources/ConformanceHost"
        )
    ],
    swiftLanguageModes: [.v6]
)
