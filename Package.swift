// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "MetaversePythonFramework",
  platforms: [
    .macOS(.v14),
    .iOS(.v17),
    .tvOS(.v17),
    .visionOS(.v1),
    .watchOS(.v10),
  ],
  products: [
    .library(
      name: "Python",
      targets: Python.products
    ),
    /// just the interpreter, for c and c++ libraries that embed or extend python
    .library(
      name: "CPython",
      targets: ["Python"]
    ),
  ],
  dependencies: [
    .package(url: "https://github.com/pvieito/PythonKit.git", from: "0.5.1"),
  ],
  targets: [
    .target(
      name: "PyBundle",
      dependencies: [
        "PythonKit",
        .target(name: "Python"),
      ],
      exclude: Python.excludes,
      resources: Python.resources,
      swiftSettings: [
        .interoperabilityMode(.C),
      ]
    ),
    Python.interpreter,
    .testTarget(
      name: "PyBundleTests",
      dependencies: ["PyBundle"]
    ),
  ]
)

/// where the interpreter comes from on the platform being built for
enum Python
{
  #if os(Linux) || os(Windows)
    /// the host's python, found through pkg-config on linux and through INCLUDE and LIB on windows
    static let interpreter: Target = .systemLibrary(
      name: "Python",
      path: "Sources/SystemPython",
      pkgConfig: "python3-embed",
      providers: [
        .apt(["python3-dev"]),
        .yum(["python3-devel"]),
      ]
    )

    /// swiftpm only allows a system library in a product by itself, PyBundle brings it along
    static let products = ["PyBundle"]

    /// the system python knows where its standard library lives, nothing is bundled
    static let resources: [Resource] = []
    static let excludes = ["Resources"]
  #else
    /// python built and patched for apple devices, one dynamic Python.framework per platform
    /// so every library in the process shares a single interpreter
    static let interpreter: Target = .binaryTarget(
      name: "Python",
      path: "Frameworks/3.11/Python.xcframework"
    )

    static let products = ["PyBundle", "Python"]

    /// the standard library each apple platform loads at runtime
    static let resources: [Resource] = [.copy("Resources/python")]
    static let excludes: [String] = []
  #endif
}
