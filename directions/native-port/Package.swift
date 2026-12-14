// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "NativePort",
    platforms: [.macOS(.v15)],
    products: [.library(name: "DiCoW", targets: ["DiCoW"])],
    dependencies: [.package(url: "https://github.com/ml-explore/mlx-swift.git", exact: "0.33.1")],
    targets: [
        .target(name: "DiCoW", dependencies: [
            .product(name: "MLX", package: "mlx-swift"), .product(name: "MLXFast", package: "mlx-swift"),
            .product(name: "MLXNN", package: "mlx-swift"),
        ]),
        .executableTarget(name: "dicow-native", dependencies: ["DiCoW"]),
    ]
)
