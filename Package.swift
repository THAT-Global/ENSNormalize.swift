// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "ENSNormalize",
    products: [
        .library(
            name: "ENSNormalize",
            targets: ["ENSNormalize"]
        )
    ],
    targets: [
        .target(
            name: "ENSNormalize",
            path: "Sources/ENSNormalize",
            // THAT fork: the .bin files stay checked in as the source of truth for
            // tools/embed-data.py, but they are NOT a resource bundle — a bundle
            // does not exist beside a cross-compiled Android .so. See
            // Sources/ENSNormalize/EmbeddedData.swift.
            exclude: ["data"]
        ),
        .testTarget(
            name: "ENSNormalizeTests",
            dependencies: ["ENSNormalize"],
            path: "Tests/ENSNormalizeTests",
            resources: [
                .process("tests")
            ]
        ),
    ]
)
