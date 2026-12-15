// swift-tools-version:5.9
import PackageDescription

let package = Package(
	name: "Notchito",
	platforms: [.macOS(.v14)],
	targets: [
		.executableTarget(name: "Notchito", path: "Sources/Notchito")
	]
)
