# Pure-Swift 3D & 2D Engine Architecture (`swift-scene` & `swift-sprite`)

## Overview

This document describes the target architecture for both repositories and their integration into Perry; listed capabilities and execution phases are not a statement that every feature is implemented. The supplied blueprint targets pure-Swift engine implementations, including a native 2D impulse solver. The current `swift-sprite` implementation uses Box2D v3 through `CBox2D` for physics and SDL3 through PureSwift/SDL's `SDL3Swift` product for hosting, so it is not currently 100% pure Swift. Replacing Box2D would be a separate implementation phase.

Two decoupled, Swift-first repositories provide modern, prefix-free, idiomatic Swift APIs for 3D and 2D rendering, physics, and asset codecs across Linux, macOS, and iOS—while serving as the underlying engines for **Perry**'s `SceneKit`, `QuickDraw 3D`, and `SpriteKit` compatibility layers.

- **`swift-scene`**: Unified 3D monorepo porting `PerryUIKit/SceneKit.swift` and **Quesa** (`jwwalker/quesa`) into pure Swift, paired with a RealityKit-inspired ECS (`SceneReality`) and pure-Swift OpenUSD/USDZ support (`SceneUSD`).
- **`swift-sprite`**: Standalone 2D monorepo providing batch-rendered sprites, tile maps, particle systems, and 2D rigid-body physics (a Swift API over Box2D v3) with zero coupling to `swift-scene`.
- **`Perry` Integration**: Thin Objective-C/Swift ABI shims (`PerrySceneKit`, `PerrySpriteKit`, and QD3D symbol exports) that delegate to `swift-scene` and `swift-sprite` and handle cross-engine FBO texture interop locally inside Perry.

---

## 1. `swift-scene` (3D Monorepo)

### Repository Structure

```text
swift-scene/
├── Package.swift
├── README.md
├── Sources/
│   ├── SceneCore/            # Pure Swift: simd math, sparse-set ECS, FrameGraph, PBR/Phong shaders, RenderBackend
│   ├── SceneGraph/           # Idiomatic 3D scene tree (Scene, Node, Mesh, Material, Light, Camera, Action, ImmediateContext)
│   ├── SceneReality/         # Idiomatic ECS API (World, Entity, Component, System, ModelEntity, WorldRenderer)
│   ├── SceneFormats/         # Pure-Swift codecs: 3DMF (ported from Quesa), .scn, .dae, .obj, .glTF 2.0
│   ├── SceneUSD/             # Pure-Swift .usda / .usdc / .usdz stage parser, writer & MaterialX bridge
│   ├── ScenePhysics/         # Pure-Swift rigid-body dynamics & BVH collision detection
│   └── SceneSDL/             # SDL3 windowing, input, and OpenGL 3.3 / GLES 3.0 / Vulkan backend
├── Tools/
│   ├── scene-convert/        # CLI converter: .3dmf <-> .scn <-> .gltf <-> .usdz
│   └── scene-viewer/         # Cross-platform SDL3 scene & format inspector
└── Tests/
    ├── SceneCoreTests/
    ├── SceneGraphTests/
    ├── SceneRealityTests/
    ├── SceneFormatsTests/
    └── SceneUSDTests/
```

### Module Responsibilities

| Module | Role & Key Types | Origin / Porting Notes |
| --- | --- | --- |
| **`SceneCore`** | `EntityID`, `ComponentStorage`, `Transform`, `BoundingBox`, `MeshBuffer`, `MaterialDescriptor`, `RenderBackend`, `FrameCommandBuffer` | Data-oriented core shared by `SceneGraph` and `SceneReality`. Standardizes on right-handed Y-up `simd` math with row/column-major adapters. |
| **`SceneGraph`** | `Scene`, `Node`, `Mesh`, `Box`, `Sphere`, `NURBSPatch`, `TriMesh`, `Material`, `Light`, `Camera`, `Action`, `Transaction`, `ImmediateContext`, `SceneRenderer` | Pure-Swift port of `PerryUIKit/SceneKit.swift` (prefix-free) combined with Quesa's immediate-mode `TQ3View` state stack and NURBS tessellators. |
| **`SceneReality`** | `World`, `Entity`, `ModelEntity`, `AnchorEntity`, `Component` (`@Component`), `System`, `SimpleMaterial`, `PhysicallyBasedMaterial`, `EnvironmentResource`, `WorldRenderer` | Native ECS API mapped 1:1 onto `SceneCore`'s sparse-set component storage and PBR/IBL pipeline. |
| **`SceneFormats`** | `Metafile3D` (`.3dmf`), `SceneArchive` (`.scn`), `ColladaDecoder` (`.dae`), `GLTFDecoder` (`.gltf`/`.glb`), `WavefrontDecoder` (`.obj`) | Pure-Swift port of Quesa's `E3FFR_3DMF_Bin` and `E3FFR_3DMF_Text` parsers/writers alongside modern asset decoders. |
| **`SceneUSD`** | `USDStage`, `USDPrim`, `USDLayer`, `USDZipArchive` (`.usda`, `.usdc`, `.usdz`) | Pure-Swift ASCII lexer, Crate binary reader, and uncompressed ZIP package codec populating `SceneReality` or `SceneGraph`. |
| **`ScenePhysics`** | `PhysicsWorld`, `PhysicsBody`, `CollisionShape`, `PhysicsJoint` | Pure-Swift rigid-body solver and raycast engine backing both `SceneGraph` and `SceneReality`. |
| **`SceneSDL`** | `SDLWindow`, `SDLRenderBackend` | Thin SDL3 host rendering `SceneRenderer` / `WorldRenderer` framebuffers via OpenGL/GLES or Vulkan. |

### `swift-scene` Execution Phases

1. **Phase 1 — Bootstrap & `SceneCore`**: Set up Swift 6 package manifest, `simd` math, row/column-major transform adapters, sparse-set ECS storage, and `RenderBackend` protocols.
2. **Phase 2 — `SceneGraph` Extraction**: Migrate `PerryUIKit/SceneKit.swift` into `SceneGraph` without `SCN` prefixes; convert `PerryUIKit` into a thin `@objc` ABI shim.
3. **Phase 3 — Quesa Pure-Swift Port**: Port Quesa's `ImmediateContext` state stack, `AttributeSet` overrides, `NURBSPatch` / `Ellipsoid` evaluators, and binary/text `3DMF` codec (`SceneFormats/ThreeDMF`).
4. **Phase 4 — Standard Codecs & `SceneSDL`**: Implement `.obj`, `.gltf`/`.glb`, `.dae`, and `.scn` decoders plus `SDLRenderBackend` and `scene-viewer`.
5. **Phase 5 — `SceneReality` & `SceneUSD`**: Implement the ECS API (`Entity`, `Component`, `System`, `WorldRenderer`), `.usda`/`.usdc`/`.usdz` support, and `scene-convert`.

---

## 2. `swift-sprite` (2D Monorepo)

### Repository Structure

```text
swift-sprite/
├── Package.swift
├── README.md
├── Sources/
│   ├── CBox2D/               # System library module for Box2D v3 (pkg-config `box2d`)
│   ├── SpriteCore/           # Pure Swift: 2D simd math, SpriteBatcher, Texture, TextureAtlas, SpriteRenderBackend
│   ├── SpriteGraph/          # Idiomatic 2D scene tree: Scene, Node, Sprite, Shape, Label, TileMap, Camera, Action, ParticleEmitter
│   ├── SpritePhysics/        # Idiomatic Swift wrapper over Box2D v3: bodies, shapes, joints, contacts, raycasts & OptionSet masks
│   ├── SpriteFormats/        # Codecs: PNG (swift-png), .atlas/.atlasc, .xcassets image sets, Tiled (.tmx / .tsx), Aseprite (.json), .sks archives
│   ├── SpriteText/           # TrueType/OpenType label fonts rasterized with FreeType (swift-freetype), font lookup by name
│   ├── SpriteSDL/            # SDL3 windowing, touch/gamepad/mouse input, OpenGL/GLES/Vulkan 2D batch renderer
│   └── SpriteAudio/          # Sound effects and scene audio nodes played through SDL_mixer
├── Scripts/
│   └── compare-spritekit.py  # macOS: renders scenes with sprite-viewer and SpriteKit, ranks differences
├── Tools/
│   └── sprite-viewer/        # Cross-platform SDL3 2D scene, atlas & particle inspector (and screenshots)
└── Tests/
    ├── SpriteCoreTests/
    ├── SpriteGraphTests/
    ├── SpritePhysicsTests/
    └── SpriteFormatsTests/
```

### Idiomatic API Mapping

| Legacy SpriteKit | `swift-sprite` (`SpriteGraph` / `SpritePhysics`) | Notes |
| --- | --- | --- |
| `SKScene` | `Scene` | Value-based `ScaleMode` (`.aspectFill`, `.aspectFit`, `.resizeFill`) and `Duration`-driven update loop. |
| `SKNode` | `Node` | Declarative `@Node2DBuilder` composition, `zPosition` sorting, and `SIMD2<Float>` transforms. |
| `SKSpriteNode` | `Sprite` | 9-patch `centerRect` slicing, anchor points, color blending, and 2D normal-map lighting. |
| `SKTexture` / `SKTextureAtlas` | `Texture`, `TextureAtlas` | `Sendable` texture handles with UV sub-rects and async atlas loading. |
| `SKAction` | `Action` | Value-type composable animations (`.sequence`, `.group`, `.repeatForever`) with `Duration` timing. |
| `SKTileMapNode` / `SKTileSet` | `TileMap`, `TileSet` | Chunked quad-buffer tile rendering supporting `.tmx` and `.sks` tile maps. |
| `SKCropNode` | `CropNode` | CPU geometric masking: content is clipped to the mask node's quads and polygons on any backend (mask texture alpha is ignored). |
| `SKShapeNode` | `ShapeNode`, `Path` | Pure-Swift vector paths with ear-clipped fills and bevel-joined strokes submitted as batcher polygons (no holes). |
| `SKEmitterNode` | `ParticleEmitter` | Contiguous Structure-of-Arrays (SOA) particle simulation with configurable emission ramps. |
| `SKPhysicsWorld` / `SKPhysicsBody` | `PhysicsWorld`, `PhysicsBody` | Box2D v3 simulation behind a Swift API with type-safe `OptionSet` collision categories and closure contact notifications. |
| `SKPhysicsJoint*` | `PinJoint`, `FixedJoint`, `DistanceJoint`, `SpringJoint` | Box2D revolute, weld and distance joints. |
| `SKLabelNode` | `Label` | Signed-distance-field (SDF) / bitmap glyph batching for resolution-independent text. |

### `swift-sprite` Execution Phases

1. **Phase 1 — `SpriteCore` + `SpriteSDL` Batch Renderer**: Build the `zPosition`/texture-sorted quad batcher, `simd_float3x3` transform hierarchy, and `TextureAtlas` loader.
2. **Phase 2 — `SpriteGraph` Core**: Implement `Scene`, `Node`, `Sprite` (with 9-patch slicing), `Camera`, `Action`, and SDF/bitmap `Label`.
3. **Phase 3 — `SpritePhysics` & `ParticleEmitter`**: Wrap Box2D v3 (bodies, shapes, joints, contact/sensor events, ray casts) behind the `SpritePhysics` API, integrate physics bodies into the `SpriteGraph` node tree, and implement the SOA particle simulator.
4. **Phase 4 — `SpriteFormats`**: Implement `.atlas`, Tiled `.tmx`/`.tsx`, Aseprite `.json`, and binary plist `.sks` archive decoders. Delivered in three parts:
   - **4a — Images & atlases**: PNG decoding through [swift-png](https://github.com/PureSwift/swift-png) (normalized to RGBA8 with its libpng-compatible read transforms, and converted to sRGB when an ICC profile or `cHRM`/`gAMA` tags another color space); SpriteKit `.atlas` folders and compiled `.atlasc`, libGDX/Spine text atlases, and Aseprite sheets. Trimmed and rotated regions are restored to their original size and orientation, then repacked.
   - **4b — Tile maps (initial implementation delivered)**: Editable `TileMap` / `TileSet` grids with cached 16×16 quad chunks; finite orthogonal Tiled `.tmx` / `.tsx` decoding with CSV data, PNG sheets, flip flags, and layer state. Includes fixtures, tests, and `sprite-viewer --tmx`. See README for supported features and remaining format limitations.
   - **4c — Scene archives (initial implementation delivered)**: Foundation property-list reading and keyed-archive reference resolution for scenes, nodes, sprites, cameras, and labels, with configurable texture/font resolvers, native fixtures, and `sprite-viewer --sks`. Circle, rectangle, convex polygon, compound, and static edge/chain/loop physics bodies plus scene gravity/speed are supported. Archived precise-collision flags map to Box2D bullet sweeps. Pinned bodies use an internal pivot at the node origin; coupling to dynamic parents requires an explicit PinJoint. Core transform/opacity/control, node-speed, and color/blend actions (including independent X/Y scale and sprite width/height resize targets, plus relative resizing and scaling sprites to a display size, and reversed relative movement/rotation/resizing/scaling/speed), ordered keyed playback, relative and root-relative child-path action dispatch with current/parent traversal and recursive search prefixes and separators, star wildcards, and bracket sets/ranges shared with `Node.childNode(withName:)` and snapshot-based `Node.nodes(matching:)` and `Node.enumerateNodes(matching:_:)` with early stopping, plus native all-match action dispatch via `Action.run(_:onNodesMatching:)` with optional per-recipient keys and matching keyed or all-action cancellation and snapshot-based matching node removal, sequences, groups, repeats, texture flipbooks and instantaneous texture replacement, and host-resolved sound playback callbacks are supported. Standalone named `Actions.sks` libraries load through `SpriteKitActionArchive`. Xcode asset catalog image sets resolve archived image names, and the viewer finds catalogs and tile set archives in a scene's parent folders. Named reference nodes expand through a caller-supplied archive resolver with shared resource caches and cycle limits. Explicit custom-node class mappings restore standard layouts with diagnostics; custom fields and behavior are not imported. Particle emitters support core emission/motion/appearance settings, texture resolution, target references, and linear alpha/scale/color keyframes, and per-particle starting color-blend variance. Grid tile maps restore baked cell selections with embedded or externally resolved named tile sets, including looping texture animations that respect inherited pause/speed. Physics joints, oriented tiles, automatic tile rules, remaining emitter/action features, and other archived classes remain future work. See README for compatibility limits.

### Physics Backend: Box2D v3

`SpritePhysics` delegates simulation to [Box2D](https://github.com/erincatto/box2d) v3 (MIT), linked as a system library through the `CBox2D` module and pkg-config (`brew install box2d`). Rather than re-implementing a solver, the Swift layer provides:

- **Value-type shape descriptions** (`PhysicsShape`) decomposed into Box2D circles, polygons (split at Box2D's 8-vertex limit) and two-sided segments.
- **Detachable bodies**: `PhysicsBody` can be configured before it joins a world; state round-trips when the Box2D body is created or destroyed.
- **SpriteKit-style filtering**: `categoryBitMask` / `collisionBitMask` map to Box2D filters (collisions are mutual), an empty collision mask turns a body into a Box2D sensor, and `contactTestBitMask` filters body-level begin/end notifications merged from Box2D contact and sensor events.
- **Units**: scene points with 100 points per meter (`b2SetLengthUnitsPerMeter(100)`, process-wide) and a fixed 60 Hz step with 4 substeps.

Platform notes: Homebrew ships Box2D 3.x. Linux distributions currently package Box2D 2.4 (incompatible API), so Linux builds need Box2D 3.x installed from source until distributions catch up.


---

## 3. Perry Compatibility & Cross-Engine Interop

`swift-scene` and `swift-sprite` remain completely independent of each other. All Objective-C/C ABI compatibility and 2D/3D texture sharing live inside **Perry**:

```text
┌──────────────────────────────────────────────────────────────────────┐
│                         Perry (Mach-O Loader)                        │
│                                                                      │
│  ┌──────────────────────────────┐  ┌──────────────────────────────┐  │
│  │   PerrySceneKit & C-QD3D     │  │       PerrySpriteKit         │  │
│  │ (SCNNode, SCNScene, Q3* ABI) │  │ (SKNode, SKScene, SKView)    │  │
│  └──────────────┬───────────────┘  └──────────────┬───────────────┘  │
│                 │         ▲              ▲        │                  │
│                 │         └──────┬───────┘        │                  │
│                 │     (Perry-only FBO/texture     │                  │
│                 │      interop: SKScene inside    │                  │
│                 │      SCNMaterial & SK3DNode)    │                  │
└─────────────────┼────────────────┼────────────────┼──────────────────┘
                  ▼                │                ▼
        ┌───────────────────┐      │      ┌───────────────────┐
        │    swift-scene    │      │      │   swift-sprite    │
        └───────────────────┘      │      └───────────────────┘
                                   └─ Zero cross-repo dependency
```

- **`PerrySceneKit`**: Exposes `@objc` `SCN*` classes and `Q3*` C ABI entry points backed by `SceneGraph` and `SceneFormats`.
- **`PerrySpriteKit`**: Exposes `@objc` `SK*` classes backed by `SpriteGraph`, `SpritePhysics`, and `SpriteFormats`.
- **Perry-Local Interop**:
  - `SCNMaterialProperty.contents = skScene`: Renders the `SpriteGraph.Scene` to an offscreen FBO texture and binds that texture ID to `SceneGraph.Material`.
  - `SK3DNode`: Renders a `SceneGraph.Scene` to an offscreen FBO texture and displays it as a `SpriteGraph.Sprite` quad in the 2D scene tree.
