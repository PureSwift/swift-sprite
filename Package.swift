// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ApproachableConcurrency"),
]

let package = Package(
    name: "swift-sprite",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
    ],
    products: [
        .library(
            name: "SpriteMath",
            targets: ["SpriteMath"]
        ),
        .library(
            name: "Physics2D",
            targets: ["Physics2D"]
        ),
        .library(
            name: "SpriteCore",
            targets: ["SpriteCore"]
        ),
        .library(
            name: "SpriteGraph",
            targets: ["SpriteGraph"]
        ),
        .library(
            name: "SpritePhysics",
            targets: ["SpritePhysics"]
        ),
        .library(
            name: "SpriteScene",
            targets: ["SpriteScene"]
        ),
        .library(
            name: "SpriteFormats",
            targets: ["SpriteFormats"]
        ),
        .library(
            name: "SpriteText",
            targets: ["SpriteText"]
        ),
        .library(
            name: "SpriteGLSL",
            targets: ["SpriteGLSL"]
        ),
        .library(
            name: "SpriteSDL",
            targets: ["SpriteSDL"]
        ),
        .library(
            name: "SpriteAudio",
            targets: ["SpriteAudio"]
        ),
        .library(
            name: "SpriteVideo",
            targets: ["SpriteVideo"]
        ),
        .executable(
            name: "sprite-viewer",
            targets: ["sprite-viewer"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/PureSwift/swift-png.git", from: "0.2.1"),
        .package(url: "https://github.com/PureSwift/SDL.git", from: "3.3.0"),
        .package(url: "https://github.com/PureSwift/swift-freetype.git", from: "0.1.1"),
        .package(url: "https://github.com/PureSwift/swift-harfbuzz.git", from: "0.1.1"),
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.0"),
    ],
    targets: [
        // Pure Swift: sine, cosine, arctangents, power and remainder ported from musl, the same bits on every platform, without libm.
        .target(
            name: "SpriteMath",
            swiftSettings: swiftSettings
        ),
        // Pure Swift: Box2D v3 ported to Swift, for 2D rigid-body physics without Box2D's C library.
        .target(
            name: "Physics2D",
            exclude: ["PHASES.md"],
            swiftSettings: swiftSettings
        ),
        // Pure Swift: 2D math, textures, atlases, quad batching and render backend protocol.
        .target(
            name: "SpriteCore",
            dependencies: ["SpriteMath"],
            swiftSettings: swiftSettings
        ),
        // System module map for the Box2D v3 C library.
        .systemLibrary(
            name: "CBox2D",
            pkgConfig: "box2d",
            providers: [
                .brew(["box2d"]),
            ]
        ),
        // Box2D's benchmark scenes, ported to Physics2D.
        .target(
            name: "Physics2DBenchmarks",
            dependencies: ["Physics2D"],
            swiftSettings: swiftSettings
        ),
        // Box2D's benchmark scenes in C, for Box2D's C library, at their release sizes.
        .target(
            name: "CBox2DBenchmarks",
            dependencies: ["CBox2D"],
            exclude: ["upstream"],
            cSettings: [.define("NDEBUG")]
        ),
        // Times Box2D's benchmark scenes in Box2D's C library and in Physics2D.
        .executableTarget(
            name: "physics2d-benchmark",
            dependencies: ["Physics2DBenchmarks", "CBox2DBenchmarks", "Physics2D"],
            swiftSettings: swiftSettings
        ),
        // 2D rigid-body physics backed by Box2D: bodies, shapes, joints, contacts and ray casts.
        .target(
            name: "SpritePhysics",
            dependencies: ["SpriteMath", "SpriteCore", "Physics2D"],
            swiftSettings: swiftSettings
        ),
        // Scene tree: Scene, Node, Sprite, Label, Camera, Action and ParticleEmitter.
        .target(
            name: "SpriteGraph",
            dependencies: ["SpriteMath", "SpriteCore", "SpritePhysics"],
            swiftSettings: swiftSettings + [.defaultIsolation(MainActor.self)]
        ),
        // Pure Swift: SpriteKit scene archives' nodes, actions, emitters, physics and tile sets as
        // data, built into SpriteGraph nodes; SpriteFormats reads them from archives.
        .target(
            name: "SpriteScene",
            dependencies: ["SpriteMath", "SpriteCore", "SpriteGraph", "SpritePhysics"],
            swiftSettings: swiftSettings + [.defaultIsolation(MainActor.self)]
        ),
        // Asset codecs: PNG, texture atlases, sprite sheets, tile maps and scene archives with physics, actions, particle emitters, and embedded or named tile maps.
        .target(
            name: "SpriteFormats",
            dependencies: [
                "SpriteCore",
                "SpriteGraph",
                "SpritePhysics",
                "SpriteScene",
                .product(name: "PNG", package: "swift-png"),
            ],
            swiftSettings: swiftSettings
        ),
        // TrueType and OpenType label fonts rasterized with FreeType, and font lookup by name.
        .target(
            name: "SpriteText",
            dependencies: ["SpriteCore", "SpriteGraph", .product(name: "FreeTypeSwift", package: "swift-freetype"),
                .product(name: "HarfBuzzSwift", package: "swift-harfbuzz")],
            swiftSettings: swiftSettings
        ),
        // Pure Swift: GLSL for OpenGL and OpenGL ES backends: the sprite vertex shader, SpriteKit-dialect
        // fragment shaders, and the lit, shadow and filter shaders with their uniforms.
        .target(
            name: "SpriteGLSL",
            dependencies: ["SpriteMath", "SpriteCore"],
            swiftSettings: swiftSettings
        ),
        // SDL3 windowing, input and batch renderer backend.
        .target(
            name: "SpriteSDL",
            dependencies: ["SpriteCore", "SpriteGLSL", .product(name: "SDL3Swift", package: "SDL")],
            swiftSettings: swiftSettings
        ),
        // Sound effect playback through SDL_mixer.
        .target(
            name: "SpriteAudio",
            dependencies: ["SpriteGraph", .product(name: "SDL3Swift", package: "SDL"),
                .product(name: "CSDL3Mixer", package: "SDL")],
            swiftSettings: swiftSettings
        ),
        // System module map for FFmpeg's decoding libraries.
        .systemLibrary(
            name: "CSpriteFFmpeg",
            pkgConfig: "libavformat",
            providers: [
                .brew(["ffmpeg"]),
                .apt(["libavformat-dev", "libavcodec-dev", "libswscale-dev", "libswresample-dev", "libavutil-dev"]),
            ]
        ),
        // Video node playback decoded with FFmpeg, with sound through SpriteAudio.
        .target(
            name: "SpriteVideo",
            dependencies: ["SpriteCore", "SpriteGraph", "SpriteAudio", "CSpriteFFmpeg",
                .product(name: "SDL3Swift", package: "SDL"), .product(name: "CSDL3Mixer", package: "SDL")],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "sprite-viewer",
            dependencies: ["SpriteCore", "SpriteGraph", "SpritePhysics", "SpriteSDL", "SpriteFormats", "SpriteText",
                "SpriteAudio", "SpriteVideo", .product(name: "SDL3Swift", package: "SDL"),
                .product(name: "ArgumentParser", package: "swift-argument-parser")],
            path: "Tools/sprite-viewer",
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteMathTests",
            dependencies: ["SpriteMath"],
            swiftSettings: swiftSettings
        ),
        // Physics2D checked against Box2D's C library.
        .testTarget(
            name: "Physics2DTests",
            dependencies: ["Physics2D", "CBox2D"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteAudioTests",
            dependencies: ["SpriteAudio", "SpriteGraph"],
            resources: [
                .copy("Fixtures"),
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteVideoTests",
            dependencies: ["SpriteVideo", "SpriteGraph", "SpriteCore", "SpriteAudio"],
            resources: [
                .copy("Fixtures"),
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteCoreTests",
            dependencies: ["SpriteCore"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpritePhysicsTests",
            dependencies: ["SpritePhysics"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteFormatsTests",
            dependencies: ["SpriteFormats", "SpriteGraph", "SpritePhysics"],
            resources: [
                .copy("Fixtures"),
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteGraphTests",
            dependencies: ["SpriteGraph"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteTextTests",
            dependencies: ["SpriteText", "SpriteGraph"],
            resources: [
                .copy("Fixtures"),
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteGLSLTests",
            dependencies: ["SpriteGLSL"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SpriteSDLTests",
            dependencies: ["SpriteSDL", "SpriteGraph", .product(name: "SDL3Swift", package: "SDL")],
            swiftSettings: swiftSettings
        ),
    ]
)
