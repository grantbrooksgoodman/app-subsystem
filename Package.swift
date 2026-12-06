// swift-tools-version: 6.2

/* Native */
import PackageDescription

// MARK: - Package

let package = Package(
    name: "AppSubsystem",
    platforms: [
        .iOS(.v26),
    ],
    products: [
        .library(
            name: "AppSubsystem",
            targets: ["AppSubsystem"]
        ),
    ],
    dependencies: [
        .package(
            url: "https://github.com/grantbrooksgoodman/alert-kit",
            exact: "9.0.3"
        ),
        .package(
            url: "https://github.com/grantbrooksgoodman/component-kit",
            exact: "6.0.0"
        ),
        .package(
            url: "https://github.com/grantbrooksgoodman/translator",
            exact: "10.0.2"
        ),
    ],
    targets: [
        .target(
            name: "AppSubsystem",
            dependencies: [
                .product(
                    name: "AlertKit",
                    package: "alert-kit",
                    moduleAliases: nil
                ),
                .product(
                    name: "ComponentKit",
                    package: "component-kit",
                    moduleAliases: nil
                ),
                .product(
                    name: "Translator",
                    package: "translator",
                    moduleAliases: nil
                ),
            ],
            path: "Sources",
            resources: [
                .process("Resources"),
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
