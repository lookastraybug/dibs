// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SpeakerLock",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "LockCore"),
        .target(name: "VoiceprintGate", dependencies: ["LockCore"], path: "directions/voiceprint-gate"),
        .executableTarget(name: "lockbench", dependencies: ["LockCore"]),
        .testTarget(name: "LockCoreTests", dependencies: ["LockCore", "VoiceprintGate"]),
    ]
)
