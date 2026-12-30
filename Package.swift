// swift-tools-version:6.0
import PackageDescription

// Lua's deepest C recursion (LUAI_MAXCCALLS levels) peaks at 95 KB of wasm stack; see docs/decisions/010-cart-runtime.md.
let wasmStackBytes = 1 << 20
// lua.h includes this header, so C and Swift share its smaller Lua stack limit; see docs/decisions/012-cpu-and-memory-budgets.md.
let luaUserHeader = "-DLUA_USER_H=\"../fes_lua_user.h\""

let package = Package(
    name: "FES",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/swiftwasm/JavaScriptKit", exact: "0.61.0"),
    ],
    targets: [
        .target(name: "Console", dependencies: ["Synth"]),
        .target(
            name: "CLua",
            cSettings: [
                // Half of Lua's default: 200 nested C calls overflowed WebKit's native stack once it was cut to iOS's 1 MB; see decision 010.
                .define("LUAI_MAXCCALLS", to: "100"),
                .unsafeFlags([luaUserHeader]),
                .define("_WASI_EMULATED_SIGNAL", .when(platforms: [.wasi])),
                .define("_WASI_EMULATED_PROCESS_CLOCKS", .when(platforms: [.wasi])),
                .unsafeFlags(["-mllvm", "-wasm-enable-sjlj"], .when(platforms: [.wasi])),
            ],
            linkerSettings: [
                .linkedLibrary("setjmp", .when(platforms: [.wasi])),
            ]
        ),
        .target(
            name: "Runtime",
            dependencies: ["CLua", "Console", "Synth"],
            swiftSettings: [.unsafeFlags(["-Xcc", luaUserHeader])]
        ),
        .executableTarget(
            name: "App",
            dependencies: [
                "Console",
                "Editors",
                "Runtime",
                "Storage",
                "Synth",
                .product(name: "JavaScriptKit", package: "JavaScriptKit"),
                .product(name: "JavaScriptEventLoop", package: "JavaScriptKit"),
            ],
            linkerSettings: [
                // wasm-ld rejects a --global-base below the stack size under --stack-first, and the Swift driver otherwise passes 4096.
                .unsafeFlags([
                    "-Xlinker", "-z", "-Xlinker", "stack-size=\(wasmStackBytes)",
                    "-Xlinker", "--stack-first", "-Xlinker", "--global-base=\(wasmStackBytes)",
                ], .when(platforms: [.wasi])),
            ]
        ),
        .target(name: "Synth"),
        .executableTarget(name: "SynthWasm", dependencies: ["Synth"]),
        .target(name: "Storage", dependencies: ["Console"]),
        .target(name: "Editors", dependencies: ["Console", "Storage"]),
        .target(name: "GoldenImage", dependencies: ["Console", "Storage"], path: "Tests/GoldenImage"),
        .testTarget(name: "ConsoleTests", dependencies: ["Console", "GoldenImage", "Synth"], exclude: ["Golden"]),
        .testTarget(name: "RuntimeTests", dependencies: ["Runtime", "Console", "GoldenImage", "Synth"], exclude: ["Golden"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage", "Console"], exclude: ["Fixtures"]),
        .testTarget(name: "EditorsTests", dependencies: ["Editors", "Console", "Storage", "GoldenImage"], exclude: ["Golden"]),
        .testTarget(name: "SynthTests", dependencies: ["Synth"], exclude: ["Golden"]),
    ]
)
