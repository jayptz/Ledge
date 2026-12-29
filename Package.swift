// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Perch",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Perch", targets: ["Perch"])
    ],
    targets: [
        .executableTarget(
            name: "Perch",
            exclude: ["Info.plist"],
            linkerSettings: [
                .linkedFramework("IOKit"),
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/Perch/Info.plist"
                ])
            ]
        )
    ]
)
