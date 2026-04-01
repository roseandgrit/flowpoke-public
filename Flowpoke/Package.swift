// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Flowpoke",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Flowpoke", targets: ["Flowpoke"])
    ],
    dependencies: [
        // SQLite wrapper (optional - we're using raw SQLite3 for now)
        // .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.0.0"),
    ],
    targets: [
        .executableTarget(
            name: "Flowpoke",
            dependencies: [],
            path: "Sources",
            resources: [
                .process("../Resources")
            ]
        )
    ]
)
