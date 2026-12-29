// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "fl_pi_llm_ui",
    platforms: [
        .iOS("13.0"),
        .macOS("11.0"),
    ],
    products: [
        .library(name: "fl-pi-llm-ui", targets: ["fl_pi_llm_ui"]),
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "fl_pi_llm_ui",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
            ]
        ),
    ]
)
