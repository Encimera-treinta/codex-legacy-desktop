// swift-tools-version:5.5
import PackageDescription
let package = Package(
    name: "CodexLegacyDesktop",
    platforms: [.macOS(.v11)],
    products: [.executable(name: "CodexLegacyDesktop", targets: ["CodexLegacyDesktop"])],
    targets: [.executableTarget(name: "CodexLegacyDesktop", path: "Sources")]
)
