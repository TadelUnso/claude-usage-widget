// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClaudeUsageWidget",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ClaudeUsageWidgetCore", targets: ["ClaudeUsageWidgetCore"]),
        .executable(name: "ClaudeUsageWidget", targets: ["ClaudeUsageWidget"]),
        .executable(name: "ClaudeUsageWidgetExtension", targets: ["ClaudeUsageWidgetExtension"]),
    ],
    dependencies: [
        // The one third-party dependency, and a deliberate exception to this
        // project's zero-dependency rule: signed in-place updates for a macOS
        // app distributed outside the App Store have no reasonable substitute.
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.0.0"),
    ],
    targets: [
        .target(
            name: "ClaudeUsageWidgetCore",
            path: "Sources/ClaudeUsageWidgetCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "ClaudeUsageWidget",
            dependencies: [
                "ClaudeUsageWidgetCore",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            path: "Sources/ClaudeUsageWidget",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // The WidgetKit extension. SwiftPM has no app-extension product type,
        // so it is built as an executable and wrapped into
        // Contents/PlugIns/ClaudeUsageWidgetExtension.appex by `make app` and
        // the release workflow.
        .executableTarget(
            name: "ClaudeUsageWidgetExtension",
            dependencies: ["ClaudeUsageWidgetCore"],
            path: "Sources/ClaudeUsageWidgetExtension",
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .unsafeFlags(["-application-extension"]),
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-application_extension",
                    // Xcode links extensions with this entry point. With
                    // Swift's own `main` the process traps inside
                    // ExtensionFoundation's bootstrap before WidgetKit ever
                    // gets to load the widget.
                    "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain",
                ]),
            ]
        ),
        .testTarget(
            name: "ClaudeUsageWidgetCoreTests",
            dependencies: ["ClaudeUsageWidgetCore"],
            path: "Tests/ClaudeUsageWidgetCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v5),
                // Swift Testing in Command Line Tools ships as a separate framework
                // (these flags are harmless with a full Xcode install)
                .unsafeFlags(["-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks"]),
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-Xlinker", "-rpath",
                    "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-Xlinker", "-rpath",
                    "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/usr/lib",
                ])
            ]
        ),
    ]
)
