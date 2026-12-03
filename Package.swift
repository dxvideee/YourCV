// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Curriculum",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "CurriculumNucleo", targets: ["CurriculumNucleo"]),
        .executable(name: "cvkit", targets: ["cvkit"]),
    ],
    targets: [
        .target(
            name: "CurriculumNucleo",
            path: "Nucleo",
            exclude: [],
            resources: [.copy("Risorse/Temi"), .copy("Risorse/Traduzioni")],
            swiftSettings: [.swiftLanguageMode(.v5), .enableUpcomingFeature("BareSlashRegexLiterals")]
        ),
        .executableTarget(
            name: "cvkit",
            dependencies: ["CurriculumNucleo"],
            path: "Riga",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "NucleoTests",
            dependencies: ["CurriculumNucleo"],
            path: "Test/Nucleo",
            resources: [.copy("../Riferimento")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
