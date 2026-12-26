// swift-tools-version: 6.0
import Foundation
import PackageDescription

// Standalone Command Line Tools can put TestingMacros in a separate plug-in
// directory beside the SDKs. Xcode discovers Swift Testing on its own.
let testSettings: [SwiftSetting] = {
    guard let sdk = ProcessInfo.processInfo.environment["SDKROOT"] else { return [] }
    let developer = URL(fileURLWithPath: sdk).deletingLastPathComponent().deletingLastPathComponent()
    let plugins = developer.appendingPathComponent("usr/lib/swift/host/plugins/testing")
    guard FileManager.default.fileExists(atPath: plugins.appendingPathComponent("libTestingMacros.dylib").path)
    else { return [] }
    return [.unsafeFlags(["-plugin-path", plugins.path])]
}()

let package = Package(
    name: "TabStage",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "TabStage", targets: ["TabStage"])],
    targets: [
        .target(name: "TabStageCore"),
        .executableTarget(name: "TabStage", dependencies: ["TabStageCore"]),
        .testTarget(name: "TabStageCoreTests", dependencies: ["TabStageCore"], swiftSettings: testSettings)
    ]
)
