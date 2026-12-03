//
//  SpriteViewer.swift
//  sprite-viewer
//
//  Renders a SpriteGraph scene through SDLRenderBackend.
//
//  Controls:
//    click        drop physics boxes and balls
//    right click  explosion: impulse + particle burst
//    g            flip gravity
//    arrow keys   pan the camera
//    + / -        zoom the camera
//    space        toggle ignoresSiblingOrder (texture-grouped batching)
//    p            pause / resume
//    escape       quit
//

import ArgumentParser
import Foundation
import SpriteFormats
import SDL3Swift
import SpriteCore
import SpriteGraph
import SpritePhysics
import SpriteSDL
import SpriteText
import SpriteVideo
import SpriteAudio

/// Generates a checkerboard tile with the given colors.
func checkerboard(size: Int, cell: Int, _ a: Color, _ b: Color) -> PixelBuffer {
    var buffer = PixelBuffer(width: size, height: size)
    for y in 0 ..< size {
        for x in 0 ..< size {
            buffer[x, y] = ((x / cell) + (y / cell)).isMultiple(of: 2) ? a : b
        }
    }
    return buffer
}

/// Generates a soft radial dot, useful for additive glows.
func radialDot(size: Int) -> PixelBuffer {
    var buffer = PixelBuffer(width: size, height: size)
    let center = Float(size) / 2
    for y in 0 ..< size {
        for x in 0 ..< size {
            let d = (Vector2(Float(x) + 0.5, Float(y) + 0.5) - center) / center
            let falloff = max(0, 1 - (d * d).sum().squareRoot())
            buffer[x, y] = Color(white: 1, alpha: falloff * falloff)
        }
    }
    return buffer
}

/// Generates a filled circle with a darker rim.
func ball(size: Int, _ fill: Color, _ rim: Color) -> PixelBuffer {
    var buffer = PixelBuffer(width: size, height: size)
    let center = Float(size) / 2
    for y in 0 ..< size {
        for x in 0 ..< size {
            let d = (Vector2(Float(x) + 0.5, Float(y) + 0.5) - center)
            let distance = (d * d).sum().squareRoot()
            if distance <= center {
                buffer[x, y] = distance > center - 3 ? rim : fill
            }
        }
    }
    return buffer
}

/// Generates a bordered panel suitable for 9-patch slicing (4 px border).
func panel(size: Int) -> PixelBuffer {
    var buffer = PixelBuffer(width: size, height: size, fill: Color(rgba: 0x10_12_18_D0))
    for y in 0 ..< size {
        for x in 0 ..< size {
            let edge = min(x, y, size - 1 - x, size - 1 - y)
            if edge < 2 {
                buffer[x, y] = Color(rgba: 0xF2_8C_28_FF)
            } else if edge < 4 {
                buffer[x, y] = Color(rgba: 0x5A_3A_1A_FF)
            }
        }
    }
    return buffer
}

final class DemoScene: Scene {

    let atlas: TextureAtlas
    let hud: Label
    let world = Node(name: "world")
    let props = Node(name: "props")
    let cameraNode = Camera()
    let textureNames = ["orange", "teal", "violet"]

    private var fpsFrames = 0
    private var fpsElapsed: Double = 0
    private var fps = 0

    init(size: Vector2, atlas: TextureAtlas, font: BitmapFont) {
        self.atlas = atlas
        self.hud = Label(text: "", font: font, fontSize: 10)
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = Color(rgba: 0x1B_1D_23_FF)

        addChild(world)
        addChild(props)
        physicsBody = PhysicsBody(edgeLoopFrom: Rect(origin: .zero, size: size))
        physicsWorld.onContactBegin = { [weak self] contact in
            self?.didBegin(contact)
        }
        addFountain()
        addChild(cameraNode)
        camera = cameraNode
        cameraNode.position = size * 0.5

        // HUD lives under the camera so it stays fixed on screen.
        let background = Sprite(texture: atlas["panel"]!)
        background.centerRect = Rect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        background.anchorPoint = [0, 1]
        background.size = [300, 78]
        background.zPosition = 100
        background.name = "hud"
        hud.horizontalAlignmentMode = .left
        hud.verticalAlignmentMode = .top
        hud.position = [12, -12]
        hud.color = Color(rgba: 0xFF_E0_B0_FF)
        hud.lineSpacing = 4
        background.addChild(hud)
        cameraNode.addChild(background)
        didChangeSize(size)

        for _ in 0 ..< 60 {
            spawn(at: Vector2(Float.random(in: 0 ... size.x), Float.random(in: 0 ... size.y)), burst: false)
        }
    }

    /// Spawns a spinning sprite with a glow; bursts fade out and remove themselves.
    func spawn(at position: Vector2, burst: Bool) {
        let sprite = Sprite(texture: atlas[textureNames.randomElement()!]!)
        sprite.position = position
        sprite.zPosition = Float(Int.random(in: 0 ... 2))
        let glow = Sprite(texture: atlas["dot"]!)
        glow.scale = [2, 2]
        glow.color = Color(red: 1, green: 0.8, blue: 0.5, alpha: 0.25)
        glow.colorBlendFactor = 1
        glow.blendMode = .add
        glow.zPosition = 10
        sprite.addChild(glow)
        world.addChild(sprite)

        sprite.run(.repeatForever(.rotate(by: .pi * Float.random(in: -1 ... 1), duration: .seconds(1))))
        let drift = Vector2(Float.random(in: -1 ... 1), Float.random(in: -1 ... 1)) * 120
        if burst {
            sprite.scale = [0.2, 0.2]
            sprite.run(.sequence([
                .group([
                    .move(by: drift * 2, duration: .seconds(1.5)),
                    .scale(to: 1, duration: .milliseconds(300)).timingMode(.easeOut),
                    .sequence([.wait(for: .seconds(1)), .fadeOut(duration: .milliseconds(500))]),
                ]),
                .removeFromParent(),
            ]))
        } else {
            let wander = Action.sequence([
                .move(by: drift, duration: .seconds(2)),
                .move(by: -drift, duration: .seconds(2)),
            ]).timingMode(.easeInEaseOut)
            let pulse = Action.sequence([
                .scale(to: 1.25, duration: .milliseconds(400)),
                .scale(to: 1, duration: .milliseconds(400)),
            ]).timingMode(.easeInEaseOut)
            sprite.run(.repeatForever(wander))
            sprite.run(.repeatForever(.sequence([pulse, .wait(for: .seconds(1), withRange: .seconds(1))])))
        }
    }

    /// Continuous additive fountain at the bottom of the arena.
    func addFountain() {
        let fountain = ParticleEmitter()
        fountain.name = "fountain"
        fountain.position = [size.x / 2, 0]
        fountain.particleTexture = atlas["dot"]
        fountain.particleBirthRate = 120
        fountain.particleLifetime = 2.5
        fountain.particleLifetimeRange = 1
        fountain.emissionAngle = .pi / 2
        fountain.emissionAngleRange = 0.35
        fountain.particleSpeed = 520
        fountain.particleSpeedRange = 120
        fountain.yAcceleration = -400
        fountain.particleScale = 0.6
        fountain.particleScaleRange = 0.3
        fountain.particleScaleSpeed = -0.15
        fountain.particleColorSequence = KeyframeSequence([
            (0, Color(red: 0.4, green: 0.8, blue: 1)),
            (0.6, Color(red: 0.2, green: 0.4, blue: 1)),
            (1, Color(red: 0.1, green: 0.1, blue: 0.5)),
        ])
        fountain.particleAlphaSequence = KeyframeSequence([(0, 0), (0.1, 0.8), (1, 0)])
        fountain.particleBlendMode = .add
        fountain.zPosition = 5
        fountain.targetNode = self
        addChild(fountain)
    }

    /// Drops a physics box or ball.
    func drop(at position: Vector2) {
        let isBall = Bool.random()
        let sprite: Sprite
        if isBall {
            sprite = Sprite(texture: atlas["ball"]!)
            sprite.size = Vector2(repeating: Float.random(in: 20 ... 40))
            sprite.physicsBody = PhysicsBody(circleOfRadius: sprite.size.x / 2)
            sprite.physicsBody?.restitution = 0.6
        } else {
            sprite = Sprite(texture: atlas[textureNames.randomElement()!]!)
            sprite.size = Vector2(Float.random(in: 24 ... 48), Float.random(in: 24 ... 48))
            sprite.physicsBody = PhysicsBody(rectangleOf: sprite.size)
        }
        sprite.position = position
        sprite.zRotation = Float.random(in: 0 ... .pi)
        sprite.zPosition = 3
        sprite.physicsBody?.contactTestBitMask = .all
        props.addChild(sprite)
    }

    /// Pushes nearby bodies away and emits a burst of sparks.
    func explode(at position: Vector2) {
        for node in props.children {
            guard let body = node.physicsBody else { continue }
            let offset = body.position - position
            let distance = max((offset * offset).sum().squareRoot(), 1)
            guard distance < 250 else { continue }
            body.applyImpulse(offset / distance * body.mass * 900 * (1 - distance / 250))
        }
        sparks(at: position, count: 80, speed: 400)
    }

    /// One-shot particle burst that removes itself when done.
    func sparks(at position: Vector2, count: Int, speed: Float) {
        let burst = ParticleEmitter()
        burst.position = position
        burst.particleTexture = atlas["dot"]
        burst.particleBirthRate = 10_000
        burst.numParticlesToEmit = count
        burst.particleLifetime = 0.6
        burst.particleLifetimeRange = 0.4
        burst.emissionAngleRange = 2 * .pi
        burst.particleSpeed = speed
        burst.particleSpeedRange = speed
        burst.yAcceleration = -600
        burst.particleScale = 0.5
        burst.particleScaleSpeed = -0.5
        burst.particleColorSequence = KeyframeSequence([(0, Color(red: 1, green: 0.9, blue: 0.5)), (1, Color(red: 1, green: 0.3, blue: 0))])
        burst.particleAlphaSequence = KeyframeSequence([(0, 1), (1, 0)])
        burst.particleBlendMode = .add
        burst.zPosition = 20
        addChild(burst)
        burst.run(.sequence([.wait(for: .seconds(1.2)), .removeFromParent()]))
    }

    /// Hard impacts throw sparks.
    func didBegin(_ contact: PhysicsContact) {
        guard contact.collisionImpulse > 4000 else { return }
        sparks(at: contact.contactPoint, count: 12, speed: 150)
    }

    override func didChangeSize(_ oldSize: Vector2) {
        // Keep the arena matching the window.
        physicsBody = PhysicsBody(edgeLoopFrom: Rect(origin: .zero, size: size))
        childNode(withName: "fountain")?.position = [size.x / 2, 0]
        // Keep the HUD pinned to the top-left of the visible area.
        childNode(withName: "//hud")?.position = Vector2(-size.x / 2 + 12, size.y / 2 - 12)
    }

    override func update(_ deltaTime: Duration) {
        let (seconds, attoseconds) = deltaTime.components
        fpsElapsed += Double(seconds) + Double(attoseconds) * 1e-18
        fpsFrames += 1
        if fpsElapsed >= 1 {
            fps = fpsFrames
            fpsFrames = 0
            fpsElapsed = 0
        }
    }

    override func didFinishUpdate() {
        let sorting = ignoresSiblingOrder ? "GROUPED" : "ORDERED"
        let particles = children.compactMap { $0 as? ParticleEmitter }.reduce(0) { $0 + $1.particleCount }
        hud.text = "\(fps) FPS  \(world.children.count + props.children.count) SPRITES\n\(props.children.count) BODIES  \(particles) PARTICLES\nZOOM \(Int(100 / cameraNode.xScale))%  \(sorting)\(isPaused ? "  PAUSED" : "")"
    }

    func handle(_ event: InputEvent) {
        switch event {
        case let .mouseDown(.right, point):
            explode(at: convertPoint(fromView: point))
        case let .mouseDown(_, point):
            let position = convertPoint(fromView: point)
            for i in 0 ..< 3 { drop(at: position + Vector2(0, Float(i) * 50)) }
        case .keyDown(.character("g")!, isRepeat: false):
            physicsWorld.gravity = -physicsWorld.gravity
        case .keyDown(.space, isRepeat: false):
            ignoresSiblingOrder.toggle()
        case .keyDown(.character("p")!, isRepeat: false):
            isPaused.toggle()
        case .keyDown(.left, _):
            cameraNode.run(.move(by: [-80 * cameraNode.xScale, 0], duration: .milliseconds(150)))
        case .keyDown(.right, _):
            cameraNode.run(.move(by: [80 * cameraNode.xScale, 0], duration: .milliseconds(150)))
        case .keyDown(.up, _):
            cameraNode.run(.move(by: [0, 80 * cameraNode.xScale], duration: .milliseconds(150)))
        case .keyDown(.down, _):
            cameraNode.run(.move(by: [0, -80 * cameraNode.xScale], duration: .milliseconds(150)))
        case .keyDown(.character("=")!, _), .keyDown(.character("+")!, _):
            cameraNode.run(.scale(to: max(cameraNode.xScale / 1.25, 0.25), duration: .milliseconds(150)), withKey: "zoom")
        case .keyDown(.character("-")!, _):
            cameraNode.run(.scale(to: min(cameraNode.xScale * 1.25, 4), duration: .milliseconds(150)), withKey: "zoom")
        default:
            break
        }
    }
}

/// Explicitly selects standard archive layouts for custom node names.
func customNodeClasses(arguments: [String]) throws -> [String: SpriteKitSceneArchive.NodeClass] {
    var mappings: [String: SpriteKitSceneArchive.NodeClass] = [:]
    for index in arguments.indices where arguments[index] == "--class" {
        guard arguments.contains("--sks"), !arguments.contains("--tmx"),
              arguments.indices.contains(index + 1) else {
            throw SceneArchiveError.invalid("--class requires --sks and a CustomName=SKNodeClass value")
        }
        let parts = arguments[index + 1].split(separator: "=", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty,
              SpriteKitSceneArchive.NodeClass(rawValue: String(parts[0])) == nil,
              let nodeClass = SpriteKitSceneArchive.NodeClass(rawValue: String(parts[1])) else {
            let choices = SpriteKitSceneArchive.NodeClass.allCases.map(\.rawValue).joined(separator: ", ")
            throw SceneArchiveError.invalid("Invalid --class mapping; use CustomName=Class with one of: " + choices)
        }
        let name = String(parts[0])
        guard mappings[name] == nil else {
            throw SceneArchiveError.invalid("Duplicate --class mapping for " + name)
        }
        mappings[name] = nodeClass
    }
    return mappings
}

struct ViewerAtlasKey: Hashable {
    let name: String
    let filtering: TextureFiltering
}

/// Runs the viewer for the options on its command line, which it reads and checks itself.
@MainActor
func runViewer(arguments: [String]) async throws {
    let muteOptions = arguments.filter { $0 == "--mute" }
    let muteSounds = !muteOptions.isEmpty
    if muteSounds {
        guard muteOptions.count == 1, arguments.contains("--sks"), !arguments.contains("--tmx") else {
            throw SceneArchiveError.invalid("--mute may be supplied once and requires --sks")
        }
    }
    let frameOptions = arguments.indices.filter { arguments[$0] == "--frames" }
    var frameLimit: Int?
    if let index = frameOptions.first {
        guard frameOptions.count == 1, arguments.indices.contains(index + 1),
              let count = Int(arguments[index + 1]), (1...1_000_000).contains(count) else {
            throw SceneArchiveError.invalid("--frames requires one integer between 1 and 1000000")
        }
        frameLimit = count
    }
    let screenshotOptions = arguments.indices.filter { arguments[$0] == "--screenshot" }
    var screenshotURL: URL?
    if let index = screenshotOptions.first {
        guard screenshotOptions.count == 1, frameLimit != nil, arguments.indices.contains(index + 1),
              !arguments[index + 1].hasPrefix("--") else {
            throw SceneArchiveError.invalid("--screenshot requires --frames and one output .png path")
        }
        screenshotURL = URL(fileURLWithPath: arguments[index + 1])
    }
    let nodeClassMappings = try customNodeClasses(arguments: arguments)
    var atlasDirectories: [String: URL] = [:]
    for index in arguments.indices where arguments[index] == "--atlas" {
        guard arguments.contains("--sks"), !arguments.contains("--tmx"),
              arguments.indices.contains(index + 1), !arguments[index + 1].hasPrefix("--") else {
            throw SceneArchiveError.invalid("--atlas requires --sks and a .atlas or .atlasc directory")
        }
        let directory = URL(fileURLWithPath: arguments[index + 1])
        let name = directory.deletingPathExtension().lastPathComponent
        guard ["atlas", "atlasc"].contains(directory.pathExtension), !name.isEmpty else {
            throw SceneArchiveError.invalid("--atlas expects a .atlas or .atlasc directory")
        }
        guard atlasDirectories[name] == nil else {
            throw SceneArchiveError.invalid("Duplicate atlas name: " + name)
        }
        atlasDirectories[name] = directory
    }
    var decodedAtlases: [String: DecodedAtlas] = [:]
    for name in atlasDirectories.keys.sorted() {
        if let directory = atlasDirectories[name] {
            decodedAtlases[name] = try await SpriteKitAtlas.decode(at: directory)
        }
    }
    // Like SpriteKit's from its bundle, atlases the scene names that weren't given with --atlas are
    // found as Name.atlasc or Name.atlas in the scene's folder or up to three parent folders, or in
    // folders directly inside them. They're decoded before the window opens, as given ones are:
    // awaiting once SDL's OpenGL renderer exists leaves its frames black on Linux.
    if !arguments.contains("--tmx"), let option = arguments.firstIndex(of: "--sks"), arguments.indices.contains(option + 1),
       let sceneData = try? Data(contentsOf: URL(fileURLWithPath: arguments[option + 1])),
       let sceneArchive = try? SpriteKitSceneArchive.decode(sceneData, customNodeClasses: nodeClassMappings) {
        var folders: [URL] = []
        var folder = URL(fileURLWithPath: arguments[option + 1]).deletingLastPathComponent()
        for _ in 0..<4 {
            folders.append(folder)
            folder = folder.deletingLastPathComponent()
        }
        let searched = folders.flatMap { folder in
            [folder] + ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])) ?? [])
                .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
        for atlasName in sceneArchive.atlasNames {
            let atlasURL = URL(fileURLWithPath: atlasName)
            let name = ["atlas", "atlasc"].contains(atlasURL.pathExtension)
                ? atlasURL.deletingPathExtension().lastPathComponent : atlasURL.lastPathComponent
            guard decodedAtlases[name] == nil else { continue }
            let candidates = searched.flatMap { [$0.appendingPathComponent(name + ".atlasc"), $0.appendingPathComponent(name + ".atlas")] }
            if let directory = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }) {
                decodedAtlases[name] = try await SpriteKitAtlas.decode(at: directory)
            }
        }
    }
    var uploadedAtlases: [ViewerAtlasKey: [TextureAtlas]] = [:]
    // Custom shaders run only in SDL's OpenGL renderer, so scenes with them open there.
    let drawsShaders: Bool = {
        guard let option = arguments.firstIndex(of: "--sks"), arguments.indices.contains(option + 1),
              let data = try? Data(contentsOf: URL(fileURLWithPath: arguments[option + 1])),
              let archive = try? SpriteKitSceneArchive.decode(data, customNodeClasses: nodeClassMappings) else { return false }
        return archive.usesShaders
    }() || arguments.contains("--shape-shaders")
    // Screenshots render offscreen at one pixel per point, so output size doesn't depend on the display.
    let window = try SpriteSDL.SDLWindow(title: "sprite-viewer", width: 960, height: 640,
        highPixelDensity: screenshotURL == nil, hidden: screenshotURL != nil,
        preferredRenderDriver: drawsShaders ? "opengl" : "gpu")
    if drawsShaders, window.rendererName != "opengl" {
        print("Custom shaders need SDL's OpenGL renderer, not \(window.rendererName); sprites draw without them.")
    }
    let backend = SDLRenderBackend(window: window)
    backend.capturesFrames = screenshotURL != nil

    let atlas = try TextureAtlas.make(
        images: [
            "orange": checkerboard(size: 64, cell: 8, Color(rgba: 0xF2_8C_28_FF), Color(rgba: 0xFF_D1_66_FF)),
            "teal": checkerboard(size: 48, cell: 12, Color(rgba: 0x1F_9E_89_FF), Color(rgba: 0x9A_E3_D5_FF)),
            "violet": checkerboard(size: 32, cell: 4, Color(rgba: 0x6A_4C_93_FF), Color(rgba: 0xC9_B6_E4_FF)),
            "dot": radialDot(size: 32),
            "panel": panel(size: 16),
            "ball": ball(size: 64, Color(rgba: 0xE8_5D_75_FF), Color(rgba: 0x8C_2A_3E_FF)),
        ],
        backend: backend,
        filtering: .nearest
    )

    let scene: Scene
    if let option = CommandLine.arguments.firstIndex(of: "--tmx") {
        guard CommandLine.arguments.indices.contains(option + 1) else {
            throw TiledError.invalid("Usage: sprite-viewer --tmx path/to/map.tmx")
        }
        let url = URL(fileURLWithPath: CommandLine.arguments[option + 1])
        let map = try TiledMap.decode(Data(contentsOf: url), relativeTo: url.deletingLastPathComponent())
        scene = Scene(size: Vector2(Float(map.columns), Float(map.rows)) * map.tileSize)
        scene.scaleMode = .aspectFit
        scene.addChild(try map.makeNode(backend: backend))
    } else if let option = CommandLine.arguments.firstIndex(of: "--sks") {
        guard CommandLine.arguments.indices.contains(option + 1) else {
            throw SceneArchiveError.invalid("Usage: sprite-viewer --sks path/to/scene.sks")
        }
        let url = URL(fileURLWithPath: CommandLine.arguments[option + 1])
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: url), customNodeClasses: nodeClassMappings)
        for diagnostic in archive.diagnostics { print(diagnostic) }
        var tileSets: [String: SpriteKitTileSetArchive] = [:]
        if let setsOption = CommandLine.arguments.firstIndex(of: "--tilesets") {
            guard CommandLine.arguments.indices.contains(setsOption + 1) else {
                throw SceneArchiveError.invalid("Usage: sprite-viewer --sks scene.sks --tilesets TileSets.sks")
            }
            let setsURL = URL(fileURLWithPath: CommandLine.arguments[setsOption + 1])
            for set in try SpriteKitTileSetArchive.decode(Data(contentsOf: setsURL)) {
                guard let name = set.name, tileSets[name] == nil else {
                    throw SceneArchiveError.invalid("Tile sets must have unique names")
                }
                tileSets[name] = set
            }
        }
        // Like a resource bundle: asset catalogs, and tile set archives unless --tilesets is given,
        // are found in the scene's folder or up to three parent folders, nearest first.
        let findTileSets = !CommandLine.arguments.contains("--tilesets")
        var catalogs: [AssetCatalog] = []
        var resourceFolders: [URL] = []
        var folder = url.deletingLastPathComponent()
        for _ in 0..<4 {
            let entries = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for entry in entries.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                if entry.pathExtension == "xcassets" {
                    catalogs.append(try AssetCatalog(contentsOf: entry))
                } else if findTileSets, entry.pathExtension == "sks", entry != url,
                          let sets = try? SpriteKitTileSetArchive.decode(Data(contentsOf: entry)) {
                    for set in sets {
                        if let name = set.name, tileSets[name] == nil { tileSets[name] = set }
                    }
                }
            }
            resourceFolders.append(folder)
            folder = folder.deletingLastPathComponent()
        }
        // Label fonts come from font files in those folders (or a Fonts folder in them), then the
        // system's fonts, rasterized at the largest size each is used at. Unknown fonts fall back
        // to the built-in bitmap font.
        var labelFontSizes = archive.labelFonts
        var fontCatalog: FontCatalog?
        var labelFonts: [String: BitmapFont] = [:]
        var debugFont: BitmapFont?
        func labelFont(named name: String) throws -> BitmapFont {
            if let font = labelFonts[name] { return font }
            if fontCatalog == nil {
                // Scene folders are searched without descending, except into a Fonts folder.
                let projectFonts = try FontCatalog(directories: resourceFolders.flatMap {
                    [$0, $0.appendingPathComponent("Fonts")]
                }, recursive: false)
                fontCatalog = FontCatalog([projectFonts, try FontCatalog(directories: FontCatalog.systemDirectories)])
            }
            var font: BitmapFont
            if let face = fontCatalog?.face(named: name) {
                font = try BitmapFont.rasterized(path: face.path, faceIndex: face.index,
                    pixelSize: labelFontSizes[name] ?? 32, backend: backend)
                // As measured from SpriteKit, AppKit spaces lines of its legacy Mac fonts at 1.2 times
                // their ascent and descent, whatever their tables say.
                if ["Helvetica", "Times", "Courier", "Palatino"].contains(face.familyName) {
                    font.lineHeight = 1.2 * (font.baseline + font.descent)
                }
            } else {
                if debugFont == nil { debugFont = try BitmapFont.debug(backend: backend) }
                print("Font \(name.isEmpty ? "(unnamed)" : name) not found; using the built-in bitmap font.")
                font = debugFont!
            }
            labelFonts[name] = font
            return font
        }
        // Sounds play unless muted. Like a resource bundle's, they're found in the searched folders
        // and the folders directly inside them (such as Sounds), adding an extension SDL_mixer
        // decodes when the name has none.
        var audioPlayer: AudioPlayer?
        var audioUnavailable = false
        func openAudio() -> AudioPlayer? {
            if audioPlayer == nil, !audioUnavailable {
                do {
                    audioPlayer = try AudioPlayer()
                } catch {
                    audioUnavailable = true
                    print("Audio is unavailable (\(error)); sounds won't play.")
                }
            }
            return audioPlayer
        }
        func soundFile(named name: String) -> String? {
            resourceFile(named: URL(fileURLWithPath: name).pathExtension.isEmpty
                ? AudioPlayer.fileExtensions.map { name + "." + $0 } : [name])
        }
        // The first of the names in a resource folder or one of its subfolders.
        func resourceFile(named names: [String]) -> String? {
            for folder in resourceFolders {
                let subfolders = ((try? FileManager.default.contentsOfDirectory(at: folder,
                    includingPropertiesForKeys: [.isDirectoryKey])) ?? [])
                    .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
                    .sorted { $0.lastPathComponent < $1.lastPathComponent }
                for directory in [folder] + subfolders {
                    for candidate in names {
                        let file = directory.appendingPathComponent(candidate)
                        if FileManager.default.fileExists(atPath: file.path) { return file.path }
                    }
                }
            }
            return nil
        }
        // Shader files, like sounds, are found in the resource folders or their subfolders.
        func shaderSource(named name: String) -> String? {
            let candidates = URL(fileURLWithPath: name).pathExtension.isEmpty ? [name + ".fsh", name] : [name]
            for folder in resourceFolders {
                let subfolders = ((try? FileManager.default.contentsOfDirectory(at: folder,
                    includingPropertiesForKeys: [.isDirectoryKey])) ?? [])
                    .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
                    .sorted { $0.lastPathComponent < $1.lastPathComponent }
                for directory in [folder] + subfolders {
                    for candidate in candidates {
                        let file = directory.appendingPathComponent(candidate)
                        if let source = try? String(contentsOf: file, encoding: .utf8) { return source }
                    }
                }
            }
            return nil
        }
        // Like SpriteKit, an image that can't be found draws as a placeholder, reported once.
        var missingImages: [TextureFiltering: Texture] = [:]
        var reportedMissingImages = Set<String>()
        let root = try archive.makeNode(textureResolver: { reference in
            @MainActor func missing(_ message: String) throws -> Texture {
                if reportedMissingImages.insert(message).inserted { print(message) }
                if let texture = missingImages[reference.filtering] { return texture }
                let texture = try backend.makeTexture(SpriteKitSceneArchive.missingImage, filtering: reference.filtering)
                missingImages[reference.filtering] = texture
                return texture
            }
            if let image = reference.image {
                return try backend.makeTexture(image, filtering: reference.filtering)
            }
            if let atlasName = reference.atlasName {
                let atlasURL = URL(fileURLWithPath: atlasName)
                let name = ["atlas", "atlasc"].contains(atlasURL.pathExtension)
                    ? atlasURL.deletingPathExtension().lastPathComponent : atlasURL.lastPathComponent
                guard let decoded = decodedAtlases[name] else {
                    return try missing("Atlas \(atlasName) not found beside the scene; drawing placeholders. Supply it with --atlas.")
                }
                let key = ViewerAtlasKey(name: name, filtering: reference.filtering)
                if uploadedAtlases[key] == nil {
                    uploadedAtlases[key] = try decoded.makeTextureAtlases(backend: backend, filtering: reference.filtering)
                }
                let textureName = SpriteKitAtlas.textureName(reference.subtextureName ?? reference.imageName)
                guard let texture = uploadedAtlases[key]?[texture: textureName] else {
                    return try missing("Image \(textureName) not found in atlas \(atlasName); drawing a placeholder.")
                }
                return texture
            }
            guard reference.subtextureName == nil else {
                throw SceneArchiveError.unsupported("Atlas subtexture without an atlas name")
            }
            var imageURL = URL(fileURLWithPath: reference.imageName, relativeTo: url.deletingLastPathComponent())
            if imageURL.pathExtension.isEmpty { imageURL.appendPathExtension("png") }
            if FileManager.default.fileExists(atPath: imageURL.path) {
                let pixels = try PixelBuffer(png: Array(Data(contentsOf: imageURL)))
                return try backend.makeTexture(pixels, filtering: reference.filtering)
            }
            for catalog in catalogs {
                if let pixels = try catalog.pixels(named: reference.imageName) {
                    return try backend.makeTexture(pixels, filtering: reference.filtering)
                }
            }
            return try missing("Image \(reference.imageName) not found; drawing a placeholder.")
        }, fontResolver: { try labelFont(named: $0) }, tileSetResolver: { tileSets[$0] }, referenceResolver: { name in
            // All named resources share the root archive's directory, like a resource bundle.
            var referenceURL = URL(fileURLWithPath: name, relativeTo: url.deletingLastPathComponent())
            if referenceURL.pathExtension.isEmpty { referenceURL.appendPathExtension("sks") }
            guard FileManager.default.fileExists(atPath: referenceURL.path) else {
                print("Scene \(name) not found; leaving its reference node empty.")
                return SpriteKitSceneArchive.missingReference
            }
            let referenced = try SpriteKitSceneArchive.decode(Data(contentsOf: referenceURL),
                customNodeClasses: nodeClassMappings)
            for diagnostic in referenced.diagnostics { print("\(name): \(diagnostic)") }
            labelFontSizes.merge(referenced.labelFonts, uniquingKeysWith: max)
            return referenced
        }, soundResolver: { name in
            if muteSounds {
                print("Muted archived sound: \(name) (action timing preserved).")
                return { _ in }
            }
            guard let path = soundFile(named: name) else {
                print("Sound \(name) not found; it won't play.")
                return { _ in }
            }
            guard let player = openAudio() else { return { _ in } }
            let sound: AudioPlayer.Sound
            do {
                sound = try player.sound(contentsOfFile: path)
            } catch {
                print("Sound \(name) can't be decoded (\(error)); it won't play.")
                return { _ in }
            }
            return { _ in try? player.play(sound) }
        }, shaderResolver: { name in
            if let source = shaderSource(named: name) { return source }
            print("Shader \(name) not found; sprites draw without it.")
            return "void main() { gl_FragColor = SKDefaultShading(); }"
        })
        if let archivedScene = root as? Scene {
            scene = archivedScene
        } else {
            scene = Scene(size: backend.drawableSize)
            scene.addChild(root)
        }
        // Like SKView presenting a scene the editor saved paused, run it and its paused nodes.
        if scene.isPaused { scene.resume() }
        // Audio nodes play through the scene's audio output, found like sound action files.
        func audioNodes(_ node: Node) -> [AudioNode] {
            ((node as? AudioNode).map { [$0] } ?? []) + node.children.flatMap(audioNodes)
        }
        let sceneAudio = audioNodes(scene)
        if muteSounds {
            for name in Set(sceneAudio.map(\.fileName)).sorted() { print("Muted audio node: \(name).") }
        } else if !sceneAudio.isEmpty, let player = openAudio() {
            scene.audioOutput = SceneAudioPlayer(player: player) { name in
                let path = soundFile(named: name)
                if path == nil { print("Sound \(name) not found; it won't play.") }
                return path
            }
        }
        // Video nodes show through the scene's video output, found like sounds.
        var hasVideo = false
        scene.enumerateDescendants { node, stop in
            if node is VideoNode { hasVideo = true; stop = true }
        }
        if hasVideo {
            // Their sound plays unless audio is muted.
            scene.videoOutput = SceneVideoPlayer(backend: backend, audio: muteSounds ? nil : openAudio()) { name in
                let path = resourceFile(named: [name])
                if path == nil { print("Video \(name) not found; it won't show.") }
                return path
            }
        }
    } else if CommandLine.arguments.contains("--shapes") {
        // A shape clipped by a crop node, measured from the frame the backend will draw.
        scene = Scene(size: backend.drawableSize)
        scene.scaleMode = .resizeFill
        scene.backgroundColor = Color(rgba: 0x1B_1D_23_FF)
        let crop = CropNode()
        crop.position = scene.size * 0.5
        crop.maskNode = Sprite(color: .white, size: [60, 40])
        let panel = ShapeNode(rectOf: [200, 200], cornerRadius: 24)
        panel.fillColor = Color(rgba: 0xE8_5D_75_FF)
        panel.lineWidth = 0
        crop.addChild(panel)
        scene.addChild(crop)
        let frame = scene.makeFrame(viewportSize: backend.drawableSize)
        if let first = frame.vertices.first?.position {
            var low = first, high = first
            for vertex in frame.vertices {
                low = pointwiseMin(low, vertex.position)
                high = pointwiseMax(high, vertex.position)
            }
            let extent = high - low
            print("Clipped shape extent: \(Int(extent.x.rounded()))x\(Int(extent.y.rounded()))")
        } else {
            print("Clipped shape extent: none")
        }
        let ring = ShapeNode(circleOfRadius: 24)
        ring.position = scene.size * 0.25
        ring.strokeColor = Color(rgba: 0xFF_E0_B0_FF)
        ring.lineWidth = 3
        scene.addChild(ring)
    } else if CommandLine.arguments.contains("--shape-shaders") {
        // Shapes whose shaders draw SpriteKit's inputs to them as colors, from left to right: a
        // fill's texture coordinates and path distance; a stroke's texture coordinates and path
        // length; a stroke's path distance; and an antialiased stroke's color.
        scene = Scene(size: backend.drawableSize)
        scene.scaleMode = .resizeFill
        scene.backgroundColor = .black
        let fill = ShapeNode(path: {
            var path = Path()
            path.addRect(Rect(x: 20, y: 20, width: 80, height: 80))
            return path
        }())
        fill.fillColor = .white
        fill.lineWidth = 0
        fill.fillShader = Shader(source: "void main() { gl_FragColor = vec4(v_tex_coord, v_path_distance, 1.0); }")
        scene.addChild(fill)
        let sources = [
            "void main() { gl_FragColor = vec4(v_tex_coord.x / 10.0, v_tex_coord.y, u_path_length / 200.0, 1.0); }",
            "void main() { gl_FragColor = vec4(v_path_distance / 200.0, 0.0, 0.0, 1.0); }",
            "void main() { gl_FragColor = v_color_mix; }",
        ]
        for (index, source) in sources.enumerated() {
            var path = Path()
            path.move(to: [20, 30])
            path.addLine(to: [120, 30])
            path.addLine(to: [120, 110])
            let stroke = ShapeNode(path: path)
            stroke.position = [Float(index + 1) * 200, 0]
            stroke.lineWidth = 10
            stroke.isAntialiased = index == 2
            stroke.strokeColor = index == 2 ? Color(red: 1, green: 0.5, blue: 0.25, alpha: 1) : .white
            stroke.strokeShader = Shader(source: source)
            scene.addChild(stroke)
        }
    } else {
        scene = DemoScene(size: backend.drawableSize, atlas: atlas, font: try .debug(backend: backend))
    }
    var running = true
    var lastTicks = SDL.ticks
    var renderedFrames = 0

    // The window shows the scene from here until the loop ends, as an SKView would.
    scene.moveToView(ofSize: backend.drawableSize)
    defer { scene.moveFromView() }
    while running {
        for event in window.pollEvents() {
            if case .quit = event { running = false }
            if case .keyDown(.escape, _) = event { running = false }
            (scene as? DemoScene)?.handle(event)
        }
        let now = SDL.ticks
        let deltaTime = frameLimit == nil ? Duration.nanoseconds(Int64(now - lastTicks)) : .seconds(1.0 / 60)
        lastTicks = now
        try scene.present(on: backend, deltaTime: deltaTime)
        // Paused scenes skip `update`, so refresh the HUD directly.
        if scene.isPaused { scene.didFinishUpdate() }
        renderedFrames += 1
        if renderedFrames == frameLimit {
            if let screenshotURL {
                guard let frame = backend.capturedFrame else {
                    throw SceneArchiveError.invalid("The renderer did not capture a frame")
                }
                try Data(frame.pngData()).write(to: screenshotURL)
                print("Saved screenshot: \(screenshotURL.path)")
            }
            print("Rendered \(renderedFrames) frames.")
            running = false
        }
    }
}

/// The command line: swift-argument-parser's help and errors, with the options passed through to
/// the viewer, which checks their combinations itself.
@main
struct SpriteViewer: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sprite-viewer",
        abstract: "Render a SpriteGraph scene through SDLRenderBackend.",
        discussion: """
        Without a scene, shows a physics demo: click drops boxes and balls, right click explodes,
        g flips gravity, the arrow keys pan, + and - zoom, space toggles ignoresSiblingOrder,
        p pauses, and escape quits.

        Options:
          --sks <scene.sks>          a SpriteKit scene archive
          --tmx <map.tmx>            a Tiled map
          --tilesets <TileSets.sks>  tile sets for --sks, rather than those found beside it
          --atlas <dir>              a .atlas or .atlasc directory for --sks (repeatable)
          --class <Name=SKClass>     a custom node class's standard layout for --sks (repeatable)
          --mute                     silence --sks's audio
          --shapes                   the crop and shape node demo
          --shape-shaders            shapes drawing their shaders' inputs
          --frames <n>               quit after n frames
          --screenshot <path.png>    with --frames, save the last frame
        """
    )

    @Argument(parsing: .allUnrecognized, help: "The options above.")
    var options: [String] = []

    @MainActor
    func run() async throws {
        try await runViewer(arguments: options)
    }
}
