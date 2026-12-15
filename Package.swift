// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Dibs",
    platforms: [.macOS(.v26)],
    dependencies: [
        // Only the diarizer is needed. This leaves out text to speech and the prebuilt text normalizer.
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.7", traits: ["Diarizer"]),
        .package(path: "directions/native-port"),
        // Updates the app from the appcast on GitHub Releases.
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.0"),
    ],
    targets: [
        .target(name: "LockCore"),
        .target(name: "VoiceprintGate", dependencies: ["LockCore"], path: "directions/voiceprint-gate"),
        .target(name: "StreamingDiarization", dependencies: ["LockCore"], path: "directions/streaming-diarization"),
        .target(
            name: "FluidModels",
            dependencies: ["LockCore", .product(name: "FluidAudio", package: "FluidAudio")]),
        .executableTarget(name: "lockbench", dependencies: ["LockCore", "VoiceprintGate", "StreamingDiarization", "FluidModels"]),
        .target(name: "LiveListening", dependencies: ["LockCore", "VoiceprintGate", "FluidModels"]),
        .executableTarget(name: "locklive", dependencies: ["LockCore", "LiveListening"]),
        .executableTarget(
            name: "Dibs",
            dependencies: ["LockCore", "LiveListening", .product(name: "DiCoW", package: "native-port"), .product(name: "Sparkle", package: "Sparkle")],
            path: "app/Sources",
            swiftSettings: [.defaultIsolation(MainActor.self), .enableUpcomingFeature("NonisolatedNonsendingByDefault")]),
        .testTarget(
            name: "DibsTests", dependencies: ["Dibs"], swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "LockCoreTests", dependencies: ["LockCore", "VoiceprintGate", "StreamingDiarization"]),
    ]
)
