// swift-tools-version:5.3
import PackageDescription

// Metal disabled: whisper.spm v1.6.2 doesn't support Metal shader embedding.
// GPU acceleration requires upgrading to whisper.cpp 1.7+ with embedded metal shaders.

#if arch(arm) || arch(arm64)
let platforms: [SupportedPlatform]? = [
    .macOS(.v11),
    .iOS(.v14),
    .watchOS(.v4),
    .tvOS(.v14)
]
#else
let platforms: [SupportedPlatform]? = nil
#endif

let package = Package(
    name: "whisper.spm",
    platforms: platforms,
    products: [
        .library(
            name: "whisper",
            targets: ["whisper"])
    ],
    targets: [
        .target(
            name: "whisper",
            path: ".",
            exclude: [
                "Sources/whisper/ggml-metal.m",
                "Sources/whisper/ggml-metal.metal",
                "Sources/whisper/coreml/whisper-encoder-impl.m",
                "Sources/whisper/coreml/whisper-encoder.mm",
            ],
            sources: [
                "Sources/whisper/ggml.c",
                "Sources/whisper/ggml-alloc.c",
                "Sources/whisper/ggml-backend.c",
                "Sources/whisper/ggml-metal.m",
                "Sources/whisper/ggml-quants.c",
                "Sources/whisper/whisper.cpp",
            ],
            publicHeadersPath: "Sources/whisper/include",
            cSettings: [
                .unsafeFlags(["-Wno-shorten-64-to-32"]),
                .define("GGML_USE_ACCELERATE"),
            ],
            linkerSettings: [
                .linkedFramework("Accelerate")
            ]
        ),
    ],
    cxxLanguageStandard: CXXLanguageStandard.cxx11
)
