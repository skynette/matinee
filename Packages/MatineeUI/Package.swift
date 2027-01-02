// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MatineeUI",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "MatineeUI", targets: ["MatineeUI"])],
    dependencies: [.package(path: "../MatineeCore")],
    targets: [.target(name: "MatineeUI", dependencies: ["MatineeCore"], resources: [.process("Resources")])]
)
