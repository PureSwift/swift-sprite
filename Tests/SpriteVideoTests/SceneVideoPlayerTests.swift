//
//  SceneVideoPlayerTests.swift
//  SpriteVideoTests
//

import Foundation
import Testing
import SpriteAudio
import SpriteCore
import SpriteGraph
@testable import SpriteVideo

@MainActor @Suite struct SceneVideoPlayerTests {

    final class Backend: SpriteRenderBackend {
        var drawableSize = Vector2(320, 240)
        var textures: [TextureID: PixelBuffer] = [:]
        var filtering: [TextureID: TextureFiltering] = [:]
        var updates = 0
        private var nextID: UInt32 = 1

        func makeTexture(_ pixels: PixelBuffer, filtering: TextureFiltering) throws -> Texture {
            let id = TextureID(rawValue: nextID)
            nextID += 1
            textures[id] = pixels
            self.filtering[id] = filtering
            return Texture(id: id, textureSize: pixels.size)
        }

        func updateTexture(_ texture: Texture, with pixels: PixelBuffer) throws {
            textures[texture.id] = pixels
            updates += 1
        }

        func destroyTexture(_ texture: Texture) {
            textures[texture.id] = nil
        }

        func render(_ frame: SpriteFrame, clearColor: Color) throws { }
    }

    func makeScene() throws -> (Scene, Backend, SceneVideoPlayer) {
        let path = try VideoDecoderTests.fixture("counter.mp4")
        let backend = Backend()
        let player = SceneVideoPlayer(backend: backend) { $0 == "counter.mp4" ? path : nil }
        let scene = Scene(size: [100, 100])
        scene.videoOutput = player
        return (scene, backend, player)
    }

    @Test func showsFramesInOneTexture() throws {
        let (scene, backend, player) = try makeScene()
        let video = VideoNode(fileNamed: "counter.mp4")
        scene.addChild(video)
        scene.advance(by: .seconds(0.1))
        let texture = try #require(video.texture)
        #expect(video.size == [32, 16])
        #expect(backend.textures[texture.id]?.width == 32)
        #expect(backend.filtering[texture.id] == .linear)
        // Paused on its first frame, the video uploads nothing more.
        scene.advance(by: .seconds(0.1))
        #expect(backend.updates == 0)
        video.play()
        scene.advance(by: .seconds(0.1))
        scene.advance(by: .seconds(0.1))
        #expect(video.texture == texture)
        #expect(backend.updates == 2)
        #expect(backend.textures[texture.id]?[16, 12].red ?? 0 > 40.0 / 255)
        withExtendedLifetime(player) { }
    }

    @Test func freesTheTextureWhenTheNodeLeaves() throws {
        let (scene, backend, player) = try makeScene()
        let video = VideoNode(fileNamed: "counter.mp4")
        scene.addChild(video)
        scene.advance(by: .seconds(0.1))
        #expect(backend.textures.count == 1)
        video.removeFromParent()
        scene.advance(by: .seconds(0.1))
        #expect(backend.textures.isEmpty)
        withExtendedLifetime(player) { }
    }

    @Test func showsNothingForMissingVideos() throws {
        let (scene, backend, player) = try makeScene()
        let video = VideoNode(fileNamed: "missing.mp4")
        scene.addChild(video)
        scene.advance(by: .seconds(0.1))
        scene.advance(by: .seconds(0.1))
        #expect(video.texture == nil)
        #expect(backend.textures.isEmpty)
        withExtendedLifetime(player) { }
    }

    @Test func playsTheVideosSoundAtItsTime() throws {
        // A device that discards samples, so tests run without audio hardware.
        setenv("SDL_AUDIO_DRIVER", "dummy", 1)
        let audio = try AudioPlayer()
        let paths = ["tone.mp4": try VideoDecoderTests.fixture("tone.mp4"),
                     "counter.mp4": try VideoDecoderTests.fixture("counter.mp4")]
        let player = SceneVideoPlayer(backend: Backend(), audio: audio) { paths[$0] }
        let scene = Scene(size: [100, 100])
        scene.videoOutput = player
        let video = VideoNode(fileNamed: "tone.mp4")
        let silent = VideoNode(fileNamed: "counter.mp4")
        scene.addChild(video)
        scene.addChild(silent)
        scene.advance(by: .seconds(0.05))
        let sound = try #require(player.sound(of: ObjectIdentifier(video)))
        #expect(player.sound(of: ObjectIdentifier(silent)) == nil)
        // Nothing plays or queues before the video plays.
        #expect(!sound.isPlaying && sound.queuedEnd == 0)
        video.play()
        scene.advance(by: .seconds(0.05))
        #expect(sound.isPlaying)
        #expect(sound.queuedEnd >= 0.05 + VideoSound.lead)
        // A seek starts the sound again at the video's time.
        video.currentTime = 0.6
        scene.advance(by: .seconds(0.05))
        #expect(sound.queuedEnd >= 0.65 + VideoSound.lead - 0.01)
        video.pause()
        scene.advance(by: .seconds(0.05))
        #expect(!sound.isPlaying)
        // Pausing the node pauses the sound too.
        video.play()
        scene.advance(by: .seconds(0.05))
        #expect(sound.isPlaying)
        video.isPaused = true
        scene.advance(by: .seconds(0.05))
        #expect(!sound.isPlaying)
    }

    @Test func staysSilentWithoutAnAudioPlayer() throws {
        let (scene, _, player) = try makeScene()
        let video = VideoNode(fileNamed: "counter.mp4")
        scene.addChild(video)
        video.play()
        scene.advance(by: .seconds(0.1))
        #expect(player.sound(of: ObjectIdentifier(video)) == nil)
    }
}
