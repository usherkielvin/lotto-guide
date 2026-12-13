// swift-tools-version: 6.0
import PackageDescription
import Foundation

// Same layout as an `xtool new` project, split in two:
//  - LottoCore: Foundation only (API models, game rules, draw schedule, peso text). Builds and tests on Linux.
//  - LottoSim:  the SwiftUI app. Needs the iOS SDK, so only xtool builds it.
// LOTTOCORE_ONLY=1 drops the app target so `swift test` can run in WSL (see scripts/test-core.sh).
let coreOnly = ProcessInfo.processInfo.environment["LOTTOCORE_ONLY"] == "1"

var targets: [Target] = [
    .target(name: "LottoCore"),
    .testTarget(name: "LottoCoreTests", dependencies: ["LottoCore"]),
]
var products: [Product] = []
if !coreOnly {
    targets.append(.target(name: "LottoSim", dependencies: ["LottoCore"]))
    products.append(.library(name: "LottoSim", targets: ["LottoSim"]))
}

let package = Package(
    name: "LottoSim",
    platforms: [.iOS("27.0"), .macOS("15.0")],
    products: products,
    targets: targets
)
